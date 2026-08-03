import type { FastifyInstance } from "fastify";
import type pg from "pg";
import { z } from "zod";
import { inTransaction, pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {
  assertOwnedPendingUploadKey,
  createDownload,
  createUpload,
  PENDING_UPLOAD_KEY_PATTERN,
  verifyUpload,
} from "../../providers/storage.js";
import { requireBusinessAccess } from "../commerce/support.js";

type Queryable = Pick<pg.Pool | pg.PoolClient, "query">;

const uuid = z.string().uuid();
const reviewBody = z.object({
  rating: z.number().int().min(1).max(5),
  body: z.string().max(5000).optional(),
  language: z.enum(["ru", "zh-Hans", "en"]).default("ru"),
});
const allowedReviewPhotoTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const maxReviewPhotoBytes = 5 * 1024 * 1024;
const maxReviewPhotos = 6;

async function loadReviewPhotoUrls(reviewId: string): Promise<string[]> {
  const rows = (
    await pool.query(
      `SELECT storage_key FROM business_review_photos
        WHERE review_id=$1
        ORDER BY sort_order ASC, created_at ASC`,
      [reviewId],
    )
  ).rows as Array<{ storage_key: string }>;
  return Promise.all(rows.map((row) => createDownload(row.storage_key)));
}

async function refreshConsumerAggregates(db: Queryable, businessId: string) {
  await db.query(
    `UPDATE businesses b SET
       like_count = (SELECT count(*)::int FROM business_likes l WHERE l.business_id = b.id),
       review_count = (
         SELECT count(*)::int FROM business_reviews r
          WHERE r.business_id = b.id AND r.moderation_state = 'APPROVED'
       ),
       rating = coalesce((
         SELECT round(avg(r.rating)::numeric, 1) FROM business_reviews r
          WHERE r.business_id = b.id AND r.moderation_state = 'APPROVED'
       ), 0),
       updated_at = now()
     WHERE b.id = $1`,
    [businessId],
  );
}

async function refreshPeerAggregates(db: Queryable, businessId: string) {
  await db.query(
    `UPDATE businesses b SET
       peer_like_count = (
         SELECT count(*)::int FROM business_peer_likes l WHERE l.subject_business_id = b.id
       ),
       peer_review_count = (
         SELECT count(*)::int FROM business_peer_reviews r
          WHERE r.subject_business_id = b.id AND r.moderation_state = 'APPROVED'
       ),
       peer_rating = coalesce((
         SELECT round(avg(r.rating)::numeric, 1) FROM business_peer_reviews r
          WHERE r.subject_business_id = b.id AND r.moderation_state = 'APPROVED'
       ), 0),
       updated_at = now()
     WHERE b.id = $1`,
    [businessId],
  );
}

async function assertBusinessExists(businessId: string) {
  const result = await pool.query(`SELECT id FROM businesses WHERE id=$1`, [businessId]);
  if (!result.rowCount) {
    throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
  }
}

async function assertPeerInteraction(
  db: Queryable,
  reviewerBusinessId: string,
  subjectBusinessId: string,
) {
  if (reviewerBusinessId === subjectBusinessId) {
    throw new ApiError(400, "INVALID_PEER", "Cannot rate your own business.");
  }
  const result = await db.query(
    `SELECT 1 FROM conversations c
      WHERE c.kind = 'B2B'
        AND (
          (c.business_id = $1 AND c.peer_business_id = $2)
          OR (c.business_id = $2 AND c.peer_business_id = $1)
        )
      LIMIT 1`,
    [reviewerBusinessId, subjectBusinessId],
  );
  if (!result.rowCount) {
    throw new ApiError(
      403,
      "PEER_INTERACTION_REQUIRED",
      "Peer likes and reviews require a prior B2B conversation.",
    );
  }
}

export async function businessSocialRoutes(app: FastifyInstance): Promise<void> {
  // ── Consumer likes ──────────────────────────────────────────────
  app.get("/me/business-likes", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT l.business_id AS id, b.public_name AS name, l.created_at
         FROM business_likes l
         JOIN businesses b ON b.id = l.business_id
        WHERE l.user_id = $1
        ORDER BY l.created_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });

  app.put("/me/business-likes/:businessId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await assertBusinessExists(businessId);
    await inTransaction(async (client) => {
      await client.query(
        `INSERT INTO business_likes(user_id, business_id) VALUES($1,$2) ON CONFLICT DO NOTHING`,
        [auth.sub, businessId],
      );
      await refreshConsumerAggregates(client, businessId);
    });
    return reply.code(204).send();
  });

  app.delete("/me/business-likes/:businessId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await inTransaction(async (client) => {
      await client.query(
        `DELETE FROM business_likes WHERE user_id=$1 AND business_id=$2`,
        [auth.sub, businessId],
      );
      await refreshConsumerAggregates(client, businessId);
    });
    return reply.code(204).send();
  });

  // ── Consumer favorites (bookmark) ───────────────────────────────
  app.get("/me/business-favorites", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT f.business_id AS id, b.public_name AS name, f.created_at
         FROM business_favorites f
         JOIN businesses b ON b.id = f.business_id
        WHERE f.user_id = $1
        ORDER BY f.created_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });

  app.put("/me/business-favorites/:businessId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await assertBusinessExists(businessId);
    await pool.query(
      `INSERT INTO business_favorites(user_id, business_id) VALUES($1,$2) ON CONFLICT DO NOTHING`,
      [auth.sub, businessId],
    );
    return reply.code(204).send();
  });

  app.delete("/me/business-favorites/:businessId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await pool.query(
      `DELETE FROM business_favorites WHERE user_id=$1 AND business_id=$2`,
      [auth.sub, businessId],
    );
    return reply.code(204).send();
  });

  // ── Consumer reviews ────────────────────────────────────────────
  app.get("/me/business-reviews", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT r.id, r.business_id, b.public_name AS business_name,
              r.rating, r.body, r.language, r.moderation_state, r.created_at, r.updated_at
         FROM business_reviews r
         JOIN businesses b ON b.id = r.business_id
        WHERE r.user_id = $1
        ORDER BY r.created_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });

  app.get("/businesses/:businessId/reviews", async (request) => {
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const query = z
      .object({ limit: z.coerce.number().int().min(1).max(50).default(20) })
      .parse(request.query);
    const result = await pool.query(
      `SELECT r.id, r.rating, r.body, r.language, r.created_at,
              u.display_name, u.avatar_key
         FROM business_reviews r
         JOIN users u ON u.id = r.user_id
        WHERE r.business_id = $1 AND r.moderation_state = 'APPROVED'
        ORDER BY r.created_at DESC
        LIMIT $2`,
      [businessId, query.limit],
    );
    const data = await Promise.all(
      result.rows.map(async (row) => ({
        ...row,
        avatar_url: row.avatar_key ? await createDownload(row.avatar_key) : null,
        photo_urls: await loadReviewPhotoUrls(row.id),
      })),
    );
    return { data };
  });

  app.post("/businesses/:businessId/reviews", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const body = reviewBody.parse(request.body);
    const key = z.string().min(8).max(100).parse(request.headers["idempotency-key"]);
    await assertBusinessExists(businessId);
    try {
      const result = await inTransaction(async (client) => {
        const inserted = await client.query(
          `INSERT INTO business_reviews(user_id, business_id, rating, body, language, idempotency_key)
           VALUES($1,$2,$3,$4,$5,$6)
           ON CONFLICT (user_id, business_id) DO UPDATE SET
             rating = excluded.rating,
             body = excluded.body,
             language = excluded.language,
             updated_at = now()
           RETURNING *`,
          [auth.sub, businessId, body.rating, body.body ?? null, body.language, key],
        );
        await refreshConsumerAggregates(client, businessId);
        return inserted.rows[0];
      });
      return reply.code(201).send({ data: result });
    } catch (error: unknown) {
      if ((error as { code?: string }).code === "23505") {
        const existing = await pool.query(
          `SELECT * FROM business_reviews WHERE user_id=$1 AND idempotency_key=$2`,
          [auth.sub, key],
        );
        if (existing.rows[0]) return reply.code(200).send({ data: existing.rows[0] });
      }
      throw error;
    }
  });

  app.patch("/business-reviews/:reviewId", async (request) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: uuid }).parse(request.params);
    const body = reviewBody.partial().parse(request.body);
    return inTransaction(async (client) => {
      const old = await client.query(
        `SELECT * FROM business_reviews WHERE id=$1 AND user_id=$2 FOR UPDATE`,
        [reviewId, auth.sub],
      );
      if (!old.rows[0]) throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
      const result = await client.query(
        `UPDATE business_reviews SET
           rating = coalesce($3, rating),
           body = coalesce($4, body),
           language = coalesce($5, language),
           updated_at = now()
         WHERE id=$1 AND user_id=$2
         RETURNING *`,
        [
          reviewId,
          auth.sub,
          body.rating ?? null,
          body.body ?? null,
          body.language ?? null,
        ],
      );
      await refreshConsumerAggregates(client, old.rows[0].business_id);
      return { data: result.rows[0] };
    });
  });

  app.delete("/business-reviews/:reviewId", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: uuid }).parse(request.params);
    await inTransaction(async (client) => {
      const old = await client.query(
        `DELETE FROM business_reviews WHERE id=$1 AND user_id=$2 RETURNING business_id`,
        [reviewId, auth.sub],
      );
      if (!old.rowCount) {
        throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
      }
      await refreshConsumerAggregates(client, old.rows[0].business_id);
    });
    return reply.code(204).send();
  });

  app.post("/business-reviews/:reviewId/photos/presign", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: uuid }).parse(request.params);
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxReviewPhotoBytes),
      })
      .parse(request.body);
    if (!allowedReviewPhotoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const owned = await pool.query(
      `SELECT id FROM business_reviews WHERE id=$1 AND user_id=$2`,
      [reviewId, auth.sub],
    );
    if (!owned.rows[0]) {
      throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
    }
    const count = (
      await pool.query(
        `SELECT count(*)::int AS n FROM business_review_photos WHERE review_id=$1`,
        [reviewId],
      )
    ).rows[0]?.n as number;
    if (count >= maxReviewPhotos) {
      throw new ApiError(
        422,
        "PHOTO_LIMIT",
        `At most ${maxReviewPhotos} photos per review.`,
      );
    }
    const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.post("/business-reviews/:reviewId/photos", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: uuid }).parse(request.params);
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedReviewPhotoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const owned = await pool.query(
      `SELECT id FROM business_reviews WHERE id=$1 AND user_id=$2`,
      [reviewId, auth.sub],
    );
    if (!owned.rows[0]) {
      throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxReviewPhotoBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    const count = (
      await pool.query(
        `SELECT count(*)::int AS n FROM business_review_photos WHERE review_id=$1`,
        [reviewId],
      )
    ).rows[0]?.n as number;
    if (count >= maxReviewPhotos) {
      throw new ApiError(
        422,
        "PHOTO_LIMIT",
        `At most ${maxReviewPhotos} photos per review.`,
      );
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'BUSINESS_REVIEW',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        reviewId,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const inserted = (
      await pool.query(
        `INSERT INTO business_review_photos(review_id, storage_key, sort_order)
         VALUES($1,$2,$3)
         RETURNING id, storage_key AS "storageKey", sort_order AS "sortOrder"`,
        [reviewId, body.key, count],
      )
    ).rows[0];
    const url = await createDownload(body.key);
    return reply.code(201).send({
      data: {
        photo: { ...inserted, url },
        photoUrls: await loadReviewPhotoUrls(reviewId),
      },
    });
  });

  app.delete("/business-reviews/:reviewId/photos/:photoId", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId, photoId } = z
      .object({ reviewId: uuid, photoId: uuid })
      .parse(request.params);
    const owned = await pool.query(
      `SELECT id FROM business_reviews WHERE id=$1 AND user_id=$2`,
      [reviewId, auth.sub],
    );
    if (!owned.rows[0]) {
      throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
    }
    const deleted = await pool.query(
      `DELETE FROM business_review_photos
        WHERE id=$1 AND review_id=$2
        RETURNING id`,
      [photoId, reviewId],
    );
    if (!deleted.rowCount) {
      throw new ApiError(404, "PHOTO_NOT_FOUND", "Review photo was not found.");
    }
    return reply.code(204).send();
  });

  // ── B2B peer likes / reviews ────────────────────────────────────
  app.get("/business/peers/:subjectBusinessId/like", async (request) => {
    const { subjectBusinessId } = z.object({ subjectBusinessId: uuid }).parse(request.params);
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const liked = await pool.query(
      `SELECT 1 FROM business_peer_likes
        WHERE reviewer_business_id=$1 AND subject_business_id=$2`,
      [query.businessId, subjectBusinessId],
    );
    const subject = await pool.query(
      `SELECT peer_like_count, peer_rating, peer_review_count FROM businesses WHERE id=$1`,
      [subjectBusinessId],
    );
    return {
      data: {
        liked: Boolean(liked.rowCount),
        peerLikeCount: subject.rows[0]?.peer_like_count ?? 0,
        peerRating: Number(subject.rows[0]?.peer_rating ?? 0),
        peerReviewCount: subject.rows[0]?.peer_review_count ?? 0,
      },
    };
  });

  app.put("/business/peers/:subjectBusinessId/like", async (request, reply) => {
    const query = z.object({ businessId: uuid }).parse(request.query);
    const auth = await requireBusinessAccess(pool, request, query.businessId);
    const { subjectBusinessId } = z.object({ subjectBusinessId: uuid }).parse(request.params);
    await assertBusinessExists(subjectBusinessId);
    await inTransaction(async (client) => {
      await assertPeerInteraction(client, query.businessId, subjectBusinessId);
      await client.query(
        `INSERT INTO business_peer_likes(reviewer_business_id, subject_business_id, author_user_id)
         VALUES($1,$2,$3) ON CONFLICT DO NOTHING`,
        [query.businessId, subjectBusinessId, auth.sub],
      );
      await refreshPeerAggregates(client, subjectBusinessId);
    });
    return reply.code(204).send();
  });

  app.delete("/business/peers/:subjectBusinessId/like", async (request, reply) => {
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const { subjectBusinessId } = z.object({ subjectBusinessId: uuid }).parse(request.params);
    await inTransaction(async (client) => {
      await client.query(
        `DELETE FROM business_peer_likes
          WHERE reviewer_business_id=$1 AND subject_business_id=$2`,
        [query.businessId, subjectBusinessId],
      );
      await refreshPeerAggregates(client, subjectBusinessId);
    });
    return reply.code(204).send();
  });

  app.get("/business/peers/:subjectBusinessId/reviews", async (request) => {
    const { subjectBusinessId } = z.object({ subjectBusinessId: uuid }).parse(request.params);
    const query = z
      .object({
        businessId: uuid.optional(),
        limit: z.coerce.number().int().min(1).max(50).default(20),
      })
      .parse(request.query);
    if (query.businessId) {
      await requireBusinessAccess(pool, request, query.businessId);
    }
    const result = await pool.query(
      `SELECT r.id, r.rating, r.body, r.language, r.created_at,
              r.reviewer_business_id, b.public_name AS reviewer_business_name,
              u.display_name
         FROM business_peer_reviews r
         JOIN businesses b ON b.id = r.reviewer_business_id
         JOIN users u ON u.id = r.author_user_id
        WHERE r.subject_business_id = $1 AND r.moderation_state = 'APPROVED'
        ORDER BY r.created_at DESC
        LIMIT $2`,
      [subjectBusinessId, query.limit],
    );
    let mine: unknown = null;
    if (query.businessId) {
      const own = await pool.query(
        `SELECT * FROM business_peer_reviews
          WHERE reviewer_business_id=$1 AND subject_business_id=$2`,
        [query.businessId, subjectBusinessId],
      );
      mine = own.rows[0] ?? null;
    }
    return { data: { reviews: result.rows, mine } };
  });

  app.post("/business/peers/:subjectBusinessId/reviews", async (request, reply) => {
    const query = z.object({ businessId: uuid }).parse(request.query);
    const auth = await requireBusinessAccess(pool, request, query.businessId);
    const { subjectBusinessId } = z.object({ subjectBusinessId: uuid }).parse(request.params);
    const body = reviewBody.parse(request.body);
    await assertBusinessExists(subjectBusinessId);
    const result = await inTransaction(async (client) => {
      await assertPeerInteraction(client, query.businessId, subjectBusinessId);
      const inserted = await client.query(
        `INSERT INTO business_peer_reviews(
           reviewer_business_id, subject_business_id, author_user_id, rating, body, language
         ) VALUES($1,$2,$3,$4,$5,$6)
         ON CONFLICT (reviewer_business_id, subject_business_id) DO UPDATE SET
           rating = excluded.rating,
           body = excluded.body,
           language = excluded.language,
           author_user_id = excluded.author_user_id,
           updated_at = now()
         RETURNING *`,
        [
          query.businessId,
          subjectBusinessId,
          auth.sub,
          body.rating,
          body.body ?? null,
          body.language,
        ],
      );
      await refreshPeerAggregates(client, subjectBusinessId);
      return inserted.rows[0];
    });
    return reply.code(201).send({ data: result });
  });
}
