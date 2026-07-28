import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { CognitoIdentityProviderClient, GetUserCommand } from "@aws-sdk/client-cognito-identity-provider";
import { config } from "../../config.js";
import { createDownload, createUpload, verifyUpload } from "../../providers/storage.js";

const cognito = new CognitoIdentityProviderClient({ region: config.S3_REGION });
const allowedAvatarTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const maxAvatarBytes = 5 * 1024 * 1024;
const pendingKeyPattern = /^pending\/[0-9-]+\/[0-9a-f-]+$/;

async function avatarUrlForKey(key: string | null | undefined): Promise<string | null> {
  if (!key) return null;
  return createDownload(key);
}

export async function userRoutes(app: FastifyInstance): Promise<void> {
  app.get("/me", async (request) => {
    const auth = requireUser(request);
    const accessToken = request.headers.authorization?.slice(7);
    const cognitoProfile = accessToken
      ? await cognito.send(new GetUserCommand({ AccessToken: accessToken }))
      : undefined;
    const attributes = Object.fromEntries(
      (cognitoProfile?.UserAttributes ?? []).map((attribute) => [
        attribute.Name,
        attribute.Value,
      ]),
    );
    if (attributes.email) {
      await pool.query(
        `UPDATE users SET email=$2,display_name=coalesce(nullif($3,''),display_name),
        email_verified_at=CASE WHEN $4='true' THEN coalesce(email_verified_at,now()) ELSE email_verified_at END,
        updated_at=now() WHERE id=$1`,
        [auth.sub, attributes.email, attributes.name ?? "", attributes.email_verified],
      );
    }
    const result = await pool.query(
      `SELECT id,email,display_name,preferred_language,avatar_key,destination_city,
              interested_categories,onboarding_completed_at
         FROM users WHERE id=$1 AND deleted_at IS NULL`,
      [auth.sub],
    );
    const memberships = await pool.query(
      `SELECT b.id AS "businessId",b.public_name AS "businessName",
              bm.business_role AS role,bm.status
         FROM business_memberships bm JOIN businesses b ON b.id=bm.business_id
        WHERE bm.user_id=$1 AND bm.status='active' AND b.status='ACTIVE'
        ORDER BY b.public_name,b.id`,
      [auth.sub],
    );
    const user = result.rows[0];
    const avatarKey = user?.avatar_key ?? null;
    const avatarUrl =
      (await avatarUrlForKey(avatarKey)) ?? attributes.picture ?? null;
    return {
      data: {
        user: {
          sub: auth.sub,
          email: attributes.email ?? user?.email ?? null,
          displayName: user?.display_name || attributes.name || auth.username,
          preferredLanguage: user?.preferred_language ?? null,
          avatarKey,
          avatarUrl,
          picture: avatarUrl,
          destinationCity: user?.destination_city ?? null,
          interestedCategories: user?.interested_categories ?? [],
          onboardingCompleted: Boolean(user?.onboarding_completed_at),
        },
        memberships: memberships.rows,
      },
    };
  });

  app.patch("/me", async (request) => {
    const auth = requireUser(request);
    const body = z
      .object({
        displayName: z.string().min(1).max(100).optional(),
        preferredLanguage: z.enum(["ru", "zh-Hans", "en"]).optional(),
        destinationCity: z.string().min(1).max(80).optional(),
        interestedCategories: z.array(z.string().min(1).max(40)).max(20).optional(),
        onboardingCompleted: z.boolean().optional(),
      })
      .refine((v) => Object.keys(v).length > 0)
      .parse(request.body);
    const result = await pool.query(
      `UPDATE users SET
         display_name=coalesce($2,display_name),
         preferred_language=coalesce($3,preferred_language),
         destination_city=coalesce($4,destination_city),
         interested_categories=coalesce($5,interested_categories),
         onboarding_completed_at=CASE
           WHEN $6::boolean IS TRUE THEN coalesce(onboarding_completed_at, now())
           WHEN $6::boolean IS FALSE THEN NULL
           ELSE onboarding_completed_at
         END,
         updated_at=now()
       WHERE id=$1
       RETURNING id,email,display_name,preferred_language,avatar_key,
                 destination_city,interested_categories,onboarding_completed_at`,
      [
        auth.sub,
        body.displayName ?? null,
        body.preferredLanguage ?? null,
        body.destinationCity ?? null,
        body.interestedCategories ?? null,
        body.onboardingCompleted ?? null,
      ],
    );
    const row = result.rows[0];
    return {
      data: {
        id: row?.id,
        email: row?.email,
        displayName: row?.display_name,
        preferredLanguage: row?.preferred_language,
        destinationCity: row?.destination_city ?? null,
        interestedCategories: row?.interested_categories ?? [],
        onboardingCompleted: Boolean(row?.onboarding_completed_at),
        avatarUrl: await avatarUrlForKey(row?.avatar_key),
      },
    };
  });

  app.post("/me/avatar/presign", async (request, reply) => {
    requireUser(request);
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxAvatarBytes),
      })
      .parse(request.body);
    if (!allowedAvatarTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const upload = await createUpload(body.contentType, body.sizeBytes);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.put("/me/avatar", async (request) => {
    const auth = requireUser(request);
    const body = z
      .object({
        key: z.string().regex(pendingKeyPattern),
        contentType: z.string(),
      })
      .parse(request.body);
    if (!allowedAvatarTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxAvatarBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'USER_AVATAR',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        auth.sub,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const result = await pool.query(
      `UPDATE users SET avatar_key=$2,updated_at=now()
       WHERE id=$1 AND deleted_at IS NULL
       RETURNING id,email,display_name,avatar_key`,
      [auth.sub, body.key],
    );
    if (!result.rows[0]) {
      throw new ApiError(404, "USER_NOT_FOUND", "User was not found.");
    }
    const avatarUrl = await createDownload(body.key);
    return {
      data: {
        avatarKey: body.key,
        avatarUrl,
        picture: avatarUrl,
      },
    };
  });

  app.delete("/me/avatar", async (request, reply) => {
    const auth = requireUser(request);
    await pool.query(
      `UPDATE users SET avatar_key=NULL,updated_at=now()
       WHERE id=$1 AND deleted_at IS NULL`,
      [auth.sub],
    );
    return reply.code(204).send();
  });

  app.get("/me/favorites", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT p.id,p.name_zh,p.name_ru,p.name_en,p.address_zh,p.address_ru,
       p.latitude,p.longitude,p.rating,p.review_count,f.created_at
       FROM favorites f JOIN places p ON p.id=f.place_id
       WHERE f.user_id=$1 ORDER BY f.created_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });
  app.put("/me/favorites/:placeId", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    await pool.query(
      "INSERT INTO favorites(user_id,place_id) VALUES($1,$2) ON CONFLICT DO NOTHING",
      [auth.sub, placeId],
    );
    return reply.code(204).send();
  });
  app.delete("/me/favorites/:placeId", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    await pool.query("DELETE FROM favorites WHERE user_id=$1 AND place_id=$2", [auth.sub, placeId]);
    return reply.code(204).send();
  });
  app.get("/collections", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT c.*,COALESCE(json_agg(json_build_object('placeId',cp.place_id,'sortOrder',cp.sort_order))
       FILTER(WHERE cp.place_id IS NOT NULL),'[]') places FROM collections c
       LEFT JOIN collection_places cp ON cp.collection_id=c.id
       WHERE c.user_id=$1 GROUP BY c.id ORDER BY c.updated_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });
  app.post("/collections", async (request, reply) => {
    const auth = requireUser(request);
    const body = z
      .object({
        name: z.string().min(1).max(100),
        description: z.string().max(500).optional(),
        privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).default("PRIVATE"),
      })
      .parse(request.body);
    const result = await pool.query(
      `INSERT INTO collections(user_id,name,description,privacy) VALUES($1,$2,$3,$4) RETURNING *`,
      [auth.sub, body.name, body.description ?? null, body.privacy],
    );
    return reply.code(201).send({ data: result.rows[0] });
  });
  app.patch("/collections/:collectionId", async (request) => {
    const auth = requireUser(request);
    const params = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const body = z
      .object({
        name: z.string().min(1).max(100).optional(),
        description: z.string().max(500).nullable().optional(),
        privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).optional(),
      })
      .parse(request.body);
    const result = await pool.query(
      `UPDATE collections SET name=coalesce($3,name),description=coalesce($4,description),
       privacy=coalesce($5,privacy),updated_at=now() WHERE id=$1 AND user_id=$2 RETURNING *`,
      [
        params.collectionId,
        auth.sub,
        body.name ?? null,
        body.description ?? null,
        body.privacy ?? null,
      ],
    );
    if (!result.rows[0]) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return { data: result.rows[0] };
  });
  app.delete("/collections/:collectionId", async (request, reply) => {
    const auth = requireUser(request);
    const { collectionId } = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const result = await pool.query("DELETE FROM collections WHERE id=$1 AND user_id=$2", [
      collectionId,
      auth.sub,
    ]);
    if (!result.rowCount) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return reply.code(204).send();
  });
}
