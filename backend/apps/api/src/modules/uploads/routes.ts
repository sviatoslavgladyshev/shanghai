import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createUpload, verifyUpload } from "../../providers/storage.js";

const allowedTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const entityTypes = z.enum(["PLACE", "REVIEW", "CATALOG_SOURCE"]);

export async function uploadRoutes(app: FastifyInstance): Promise<void> {
  app.post("/uploads", async (request, reply) => {
    requireUser(request);
    const body = z.object({
      entityType: entityTypes,
      entityId: z.string().uuid(),
      contentType: z.string(),
      sizeBytes: z.number().int().positive().max(15 * 1024 * 1024)
    }).parse(request.body);
    if (!allowedTypes.has(body.contentType)) throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    if (body.entityType === "CATALOG_SOURCE") {
      const catalog = (await pool.query(`SELECT id FROM business_catalogs WHERE id=$1`, [body.entityId])).rows[0];
      if (!catalog) throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");
    }
    return reply.code(201).send({ data: await createUpload(body.contentType, body.sizeBytes) });
  });
  app.post("/uploads/complete", async (request, reply) => {
    const auth = requireUser(request);
    const body = z.object({
      key: z.string().regex(/^pending\/[0-9-]+\/[0-9a-f-]+$/),
      entityType: entityTypes,
      entityId: z.string().uuid(),
      contentType: z.string()
    }).parse(request.body);
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > 15 * 1024 * 1024) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    const result = await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,$2,$3,$4,$5,$6,now()) RETURNING *`,
      [auth.sub, body.entityType, body.entityId, body.key, head.ContentType ?? body.contentType, head.ContentLength]
    );
    return reply.code(201).send({ data: result.rows[0] });
  });
}
