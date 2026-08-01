import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {
  assertOwnedPendingUploadKey,
  createDownload,
  createUpload,
  PENDING_UPLOAD_KEY_PATTERN,
  verifyUpload,
} from "../../providers/storage.js";
import {
  requireBusinessAccess,
  requireBusinessPermission,
} from "../commerce/support.js";

const uuid = z.string().uuid();
const postKind = z.enum(["announcement", "event", "promo"]);
const postStatus = z.enum(["draft", "published", "archived"]);
const allowedImageTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const maxImageBytes = 5 * 1024 * 1024;

async function mapPost(row: Record<string, unknown>) {
  const imageKey = (row.imageKey ?? row.image_key) as string | null | undefined;
  return {
    id: row.id,
    businessId: row.businessId ?? row.business_id,
    businessName: row.businessName ?? row.business_name ?? undefined,
    kind: row.kind,
    title: row.title,
    body: row.body,
    imageKey: imageKey ?? null,
    imageUrl: imageKey ? await createDownload(imageKey) : null,
    linkUrl: row.linkUrl ?? row.link_url ?? null,
    startsAt: row.startsAt ?? row.starts_at ?? null,
    endsAt: row.endsAt ?? row.ends_at ?? null,
    locationText: row.locationText ?? row.location_text ?? null,
    status: row.status,
    publishedAt: row.publishedAt ?? row.published_at ?? null,
    priority: Number(row.priority ?? 0),
    metadata: row.metadata ?? {},
    createdAt: row.createdAt ?? row.created_at,
    updatedAt: row.updatedAt ?? row.updated_at,
  };
}

const postSelect = `
  id,
  business_id AS "businessId",
  kind,
  title,
  body,
  image_key AS "imageKey",
  link_url AS "linkUrl",
  starts_at AS "startsAt",
  ends_at AS "endsAt",
  location_text AS "locationText",
  status,
  published_at AS "publishedAt",
  priority,
  metadata,
  created_at AS "createdAt",
  updated_at AS "updatedAt"
`;

export async function businessPostsRoutes(app: FastifyInstance) {
  app.get("/businesses/:businessId/posts", async (request) => {
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const query = z
      .object({
        status: postStatus.optional(),
        includeDrafts: z.coerce.boolean().optional(),
      })
      .parse(request.query);

    const authHeader = request.headers.authorization;
    let includeDrafts = false;
    if (authHeader && query.includeDrafts) {
      await requireBusinessAccess(pool, request, businessId);
      includeDrafts = true;
    } else if (authHeader && query.status) {
      await requireBusinessAccess(pool, request, businessId);
      includeDrafts = true;
    }

    const result = await pool.query(
      `SELECT ${postSelect}
         FROM business_posts
        WHERE business_id=$1
          AND (
            CASE
              WHEN $2::boolean THEN ($3::text IS NULL OR status=$3)
              ELSE status='published'
                   AND (ends_at IS NULL OR ends_at > now())
            END
          )
        ORDER BY
          CASE WHEN status='published' THEN 0 ELSE 1 END,
          coalesce(published_at, created_at) DESC,
          priority DESC`,
      [businessId, includeDrafts, query.status ?? null],
    );
    return {
      data: await Promise.all(result.rows.map((row) => mapPost(row))),
    };
  });

  app.post("/businesses/:businessId/posts", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        kind: postKind,
        title: z.string().trim().min(1).max(200),
        body: z.string().trim().max(8000).default(""),
        linkUrl: z.string().url().max(500).nullable().optional(),
        startsAt: z.string().datetime().nullable().optional(),
        endsAt: z.string().datetime().nullable().optional(),
        locationText: z.string().trim().max(300).nullable().optional(),
        status: postStatus.default("draft"),
      })
      .parse(request.body);

    const publishedAt = body.status === "published" ? new Date() : null;
    const result = await pool.query(
      `INSERT INTO business_posts(
         business_id, kind, title, body, link_url, starts_at, ends_at,
         location_text, status, published_at
       ) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)
       RETURNING ${postSelect}`,
      [
        businessId,
        body.kind,
        body.title,
        body.body,
        body.linkUrl ?? null,
        body.startsAt ?? null,
        body.endsAt ?? null,
        body.locationText ?? null,
        body.status,
        publishedAt,
      ],
    );
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.post_created',$3,$4)`,
      [auth.sub, businessId, { postId: result.rows[0].id }, request.id],
    );
    return reply.code(201).send({ data: await mapPost(result.rows[0]) });
  });

  app.get("/businesses/:businessId/posts/:postId", async (request) => {
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    const result = await pool.query(
      `SELECT ${postSelect} FROM business_posts WHERE id=$1 AND business_id=$2`,
      [postId, businessId],
    );
    const row = result.rows[0];
    if (!row) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
    if (row.status !== "published") {
      await requireBusinessAccess(pool, request, businessId);
    }
    return { data: await mapPost(row) };
  });

  app.patch("/businesses/:businessId/posts/:postId", async (request) => {
    const auth = requireUser(request);
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        kind: postKind.optional(),
        title: z.string().trim().min(1).max(200).optional(),
        body: z.string().trim().max(8000).optional(),
        linkUrl: z.string().url().max(500).nullable().optional(),
        startsAt: z.string().datetime().nullable().optional(),
        endsAt: z.string().datetime().nullable().optional(),
        locationText: z.string().trim().max(300).nullable().optional(),
        status: postStatus.optional(),
        imageKey: z.string().nullable().optional(),
      })
      .refine((value) => Object.keys(value).length > 0)
      .parse(request.body);

    const existing = (
      await pool.query(
        `SELECT status, published_at FROM business_posts WHERE id=$1 AND business_id=$2`,
        [postId, businessId],
      )
    ).rows[0];
    if (!existing) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");

    let publishedAt = existing.published_at;
    if (body.status === "published" && existing.status !== "published") {
      publishedAt = new Date();
    }
    if (body.status === "draft" || body.status === "archived") {
      // keep published_at history
    }

    const result = await pool.query(
      `UPDATE business_posts SET
         kind=coalesce($3,kind),
         title=coalesce($4,title),
         body=coalesce($5,body),
         link_url=CASE WHEN $6::boolean THEN $7 ELSE link_url END,
         starts_at=CASE WHEN $8::boolean THEN $9 ELSE starts_at END,
         ends_at=CASE WHEN $10::boolean THEN $11 ELSE ends_at END,
         location_text=CASE WHEN $12::boolean THEN $13 ELSE location_text END,
         status=coalesce($14,status),
         image_key=CASE WHEN $15::boolean THEN $16 ELSE image_key END,
         published_at=$17,
         updated_at=now()
       WHERE id=$1 AND business_id=$2
       RETURNING ${postSelect}`,
      [
        postId,
        businessId,
        body.kind ?? null,
        body.title ?? null,
        body.body ?? null,
        body.linkUrl !== undefined,
        body.linkUrl ?? null,
        body.startsAt !== undefined,
        body.startsAt ?? null,
        body.endsAt !== undefined,
        body.endsAt ?? null,
        body.locationText !== undefined,
        body.locationText ?? null,
        body.status ?? null,
        body.imageKey !== undefined,
        body.imageKey ?? null,
        publishedAt,
      ],
    );
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.post_updated',$3,$4)`,
      [auth.sub, businessId, { postId, fields: Object.keys(body) }, request.id],
    );
    return { data: await mapPost(result.rows[0]) };
  });

  app.delete("/businesses/:businessId/posts/:postId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const result = await pool.query(
      `DELETE FROM business_posts WHERE id=$1 AND business_id=$2 RETURNING id`,
      [postId, businessId],
    );
    if (!result.rows[0]) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.post_deleted',$3,$4)`,
      [auth.sub, businessId, { postId }, request.id],
    );
    return reply.code(204).send();
  });

  app.post("/businesses/:businessId/posts/:postId/publish", async (request) => {
    const auth = requireUser(request);
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const result = await pool.query(
      `UPDATE business_posts SET
         status='published',
         published_at=coalesce(published_at, now()),
         updated_at=now()
       WHERE id=$1 AND business_id=$2
       RETURNING ${postSelect}`,
      [postId, businessId],
    );
    if (!result.rows[0]) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.post_published',$3,$4)`,
      [auth.sub, businessId, { postId }, request.id],
    );
    return { data: await mapPost(result.rows[0]) };
  });

  app.post("/businesses/:businessId/posts/:postId/archive", async (request) => {
    const auth = requireUser(request);
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const result = await pool.query(
      `UPDATE business_posts SET status='archived', updated_at=now()
       WHERE id=$1 AND business_id=$2
       RETURNING ${postSelect}`,
      [postId, businessId],
    );
    if (!result.rows[0]) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
    return { data: await mapPost(result.rows[0]) };
  });

  app.post(
    "/businesses/:businessId/posts/:postId/image/presign",
    async (request, reply) => {
      const auth = requireUser(request);
      const { businessId, postId } = z
        .object({ businessId: uuid, postId: uuid })
        .parse(request.params);
      await requireBusinessPermission(pool, request, businessId, "business.update");
      const exists = (
        await pool.query(
          `SELECT id FROM business_posts WHERE id=$1 AND business_id=$2`,
          [postId, businessId],
        )
      ).rows[0];
      if (!exists) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
      const body = z
        .object({
          contentType: z.string(),
          sizeBytes: z.number().int().positive().max(maxImageBytes),
        })
        .parse(request.body);
      if (!allowedImageTypes.has(body.contentType)) {
        throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
      }
      const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
      return reply.code(201).send({
        data: {
          key: upload.key,
          uploadUrl: upload.url,
          expiresIn: upload.expiresIn,
        },
      });
    },
  );

  app.put("/businesses/:businessId/posts/:postId/image", async (request) => {
    const auth = requireUser(request);
    const { businessId, postId } = z
      .object({ businessId: uuid, postId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedImageTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxImageBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'BUSINESS_POST',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        postId,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const result = await pool.query(
      `UPDATE business_posts SET image_key=$3, updated_at=now()
       WHERE id=$1 AND business_id=$2
       RETURNING ${postSelect}`,
      [postId, businessId, body.key],
    );
    if (!result.rows[0]) throw new ApiError(404, "POST_NOT_FOUND", "Post was not found.");
    return { data: await mapPost(result.rows[0]) };
  });

  app.get("/directory/posts", async (request) => {
    const query = z
      .object({
        city: z.string().trim().max(100).optional(),
        limit: z.coerce.number().int().min(1).max(50).default(20),
      })
      .parse(request.query);
    const values: unknown[] = [];
    let cityFilter = "";
    if (query.city) {
      values.push(query.city);
      cityFilter = `AND (b.city ILIKE $${values.length} OR b.address ILIKE '%' || $${values.length} || '%')`;
    }
    values.push(query.limit);
    const result = await pool.query(
      `SELECT p.id,
              p.business_id AS "businessId",
              b.public_name AS "businessName",
              p.kind,
              p.title,
              p.body,
              p.image_key AS "imageKey",
              p.link_url AS "linkUrl",
              p.starts_at AS "startsAt",
              p.ends_at AS "endsAt",
              p.location_text AS "locationText",
              p.status,
              p.published_at AS "publishedAt",
              p.priority,
              p.metadata,
              p.created_at AS "createdAt",
              p.updated_at AS "updatedAt"
         FROM business_posts p
         JOIN businesses b ON b.id=p.business_id
        WHERE p.status='published'
          AND b.status='ACTIVE'
          AND (p.ends_at IS NULL OR p.ends_at > now())
          ${cityFilter}
        ORDER BY p.priority DESC, p.published_at DESC NULLS LAST
        LIMIT $${values.length}`,
      values,
    );
    return {
      data: await Promise.all(result.rows.map((row) => mapPost(row))),
    };
  });
}
