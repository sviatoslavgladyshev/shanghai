import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { inTransaction, pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";

const reviewBody = z.object({
  rating: z.number().int().min(1).max(5),
  body: z.string().max(5000).optional(),
  language: z.enum(["ru", "zh-Hans", "en"]),
  visitDate: z.string().date().optional(),
  categoryRatings: z.record(z.string(), z.number().int().min(1).max(5)).default({})
});

export async function reviewRoutes(app: FastifyInstance): Promise<void> {
  app.get("/places/:placeId/reviews", async (request) => {
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    const query = z.object({ limit: z.coerce.number().int().min(1).max(50).default(20) }).parse(request.query);
    const result = await pool.query(
      `SELECT r.id,r.rating,r.body,r.language,r.visit_date,r.helpful_count,r.business_response,
       r.created_at,u.display_name,u.avatar_key FROM reviews r JOIN users u ON u.id=r.user_id
       WHERE r.place_id=$1 AND r.moderation_state='APPROVED' ORDER BY r.created_at DESC LIMIT $2`,
      [placeId, query.limit]
    );
    return { data: result.rows };
  });
  app.post("/places/:placeId/reviews", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    const body = reviewBody.parse(request.body);
    const key = z.string().min(8).max(100).parse(request.headers["idempotency-key"]);
    try {
      const result = await pool.query(
        `INSERT INTO reviews(user_id,place_id,rating,body,language,visit_date,category_ratings,idempotency_key)
         VALUES($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
        [auth.sub, placeId, body.rating, body.body ?? null, body.language, body.visitDate ?? null, body.categoryRatings, key]
      );
      return reply.code(201).send({ data: result.rows[0] });
    } catch (error: unknown) {
      if ((error as { code?: string }).code === "23505") {
        const existing = await pool.query("SELECT * FROM reviews WHERE user_id=$1 AND idempotency_key=$2", [auth.sub, key]);
        return reply.code(200).send({ data: existing.rows[0] });
      }
      throw error;
    }
  });
  app.patch("/reviews/:reviewId", async (request) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: z.string().uuid() }).parse(request.params);
    const body = reviewBody.partial().parse(request.body);
    return inTransaction(async (client) => {
      const old = await client.query("SELECT * FROM reviews WHERE id=$1 AND user_id=$2 FOR UPDATE", [reviewId, auth.sub]);
      if (!old.rows[0]) throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
      await client.query("INSERT INTO review_edits(review_id,editor_id,before_data) VALUES($1,$2,$3)", [reviewId, auth.sub, old.rows[0]]);
      const result = await client.query(
        `UPDATE reviews SET rating=coalesce($3,rating),body=coalesce($4,body),
         language=coalesce($5,language),visit_date=coalesce($6,visit_date),
         moderation_state='PENDING',updated_at=now() WHERE id=$1 AND user_id=$2 RETURNING *`,
        [reviewId, auth.sub, body.rating ?? null, body.body ?? null, body.language ?? null, body.visitDate ?? null]
      );
      return { data: result.rows[0] };
    });
  });
  app.delete("/reviews/:reviewId", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: z.string().uuid() }).parse(request.params);
    const result = await pool.query("DELETE FROM reviews WHERE id=$1 AND user_id=$2", [reviewId, auth.sub]);
    if (!result.rowCount) throw new ApiError(404, "REVIEW_NOT_FOUND", "Review was not found.");
    return reply.code(204).send();
  });
  app.post("/reviews/:reviewId/helpful", async (request, reply) => {
    const auth = requireUser(request);
    const { reviewId } = z.object({ reviewId: z.string().uuid() }).parse(request.params);
    await pool.query(
      `WITH inserted AS (INSERT INTO review_helpful(review_id,user_id) VALUES($1,$2)
       ON CONFLICT DO NOTHING RETURNING 1)
       UPDATE reviews SET helpful_count=helpful_count+(SELECT count(*) FROM inserted) WHERE id=$1`,
      [reviewId, auth.sub]
    );
    return reply.code(204).send();
  });
}
