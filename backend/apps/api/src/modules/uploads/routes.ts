import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {
  assertOwnedPendingUploadKey,
  createUpload,
  PENDING_UPLOAD_KEY_PATTERN,
  verifyUpload,
} from "../../providers/storage.js";
import { assertCanModifyUploadEntity, uploadEntityTypes } from "./authorize.js";

const imageTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const catalogDocumentTypes = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "application/pdf",
  "application/msword",
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  "application/vnd.ms-excel",
  "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
]);
const MAX_IMAGE_BYTES = 15 * 1024 * 1024;
const MAX_CATALOG_BYTES = 25 * 1024 * 1024;

function allowedTypesFor(entityType: z.infer<typeof uploadEntityTypes>) {
  return entityType === "CATALOG_SOURCE" ? catalogDocumentTypes : imageTypes;
}

function maxBytesFor(entityType: z.infer<typeof uploadEntityTypes>) {
  return entityType === "CATALOG_SOURCE" ? MAX_CATALOG_BYTES : MAX_IMAGE_BYTES;
}

const uploadBody = z.object({
  entityType: uploadEntityTypes,
  entityId: z.string().uuid(),
  contentType: z.string(),
  sizeBytes: z.number().int().positive(),
});

const completeBody = z.object({
  key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
  entityType: uploadEntityTypes,
  entityId: z.string().uuid(),
  contentType: z.string(),
});

function parseUploadBody<T>(schema: z.ZodType<T>, data: unknown): T {
  const parsed = schema.safeParse(data);
  if (!parsed.success) {
    throw new ApiError(400, "VALIDATION_ERROR", "Request validation failed.");
  }
  return parsed.data;
}

export async function uploadRoutes(app: FastifyInstance): Promise<void> {
  app.post(
    "/uploads",
    {
      // Abuse hook — tighter than the global budget for presign minting.
      config: { rateLimit: { max: 40, timeWindow: "1 minute" } },
    },
    async (request, reply) => {
      const auth = requireUser(request);
      const body = parseUploadBody(uploadBody, request.body);
      const allowed = allowedTypesFor(body.entityType);
      const maxBytes = maxBytesFor(body.entityType);
      if (!allowed.has(body.contentType)) {
        throw new ApiError(
          415,
          "UNSUPPORTED_MEDIA_TYPE",
          body.entityType === "CATALOG_SOURCE"
            ? "Supported: JPEG, PNG, WebP, PDF, Word, Excel."
            : "Unsupported image type.",
        );
      }
      if (body.sizeBytes > maxBytes) {
        throw new ApiError(
          400,
          "FILE_TOO_LARGE",
          `File must be under ${Math.floor(maxBytes / (1024 * 1024))} MB.`,
        );
      }
      await assertCanModifyUploadEntity(pool, request, body.entityType, body.entityId);
      return reply
        .code(201)
        .send({ data: await createUpload(body.contentType, body.sizeBytes, auth.sub) });
    },
  );

  app.post(
    "/uploads/complete",
    {
      config: { rateLimit: { max: 40, timeWindow: "1 minute" } },
    },
    async (request, reply) => {
      const auth = requireUser(request);
      const body = parseUploadBody(completeBody, request.body);
      assertOwnedPendingUploadKey(body.key, auth.sub);
      const allowed = allowedTypesFor(body.entityType);
      const maxBytes = maxBytesFor(body.entityType);
      if (!allowed.has(body.contentType)) {
        throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported file type.");
      }
      await assertCanModifyUploadEntity(pool, request, body.entityType, body.entityId);
      const head = await verifyUpload(body.key);
      if (!head.ContentLength || head.ContentLength > maxBytes) {
        throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
      }
      const result = await pool.query(
        `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
         VALUES($1,$2,$3,$4,$5,$6,now()) RETURNING *`,
        [
          auth.sub,
          body.entityType,
          body.entityId,
          body.key,
          head.ContentType ?? body.contentType,
          head.ContentLength,
        ],
      );
      return reply.code(201).send({ data: result.rows[0] });
    },
  );
}
