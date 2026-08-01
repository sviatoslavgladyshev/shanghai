import type { FastifyRequest } from "fastify";
import { z } from "zod";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {
  actorHasBusinessPermission,
  type Queryable,
} from "../commerce/support.js";

export const uploadEntityTypes = z.enum(["PLACE", "REVIEW", "CATALOG_SOURCE"]);
export type UploadEntityType = z.infer<typeof uploadEntityTypes>;

export type UploadEntityAccess = {
  auth: NonNullable<FastifyRequest["auth"]>;
  entityType: UploadEntityType;
  entityId: string;
  /** Present for business-scoped entity types (catalog / claimed place). */
  businessId?: string;
};

/**
 * Resolves the upload target and confirms the authenticated actor may attach media.
 * Missing and unauthorized targets both map to 404 so existence is not leaked across tenants.
 */
export async function assertCanModifyUploadEntity(
  db: Queryable,
  request: FastifyRequest,
  entityType: UploadEntityType,
  entityId: string,
): Promise<UploadEntityAccess> {
  const auth = requireUser(request);

  switch (entityType) {
    case "REVIEW": {
      const review = (
        await db.query<{ id: string; user_id: string }>(
          `SELECT id, user_id FROM reviews WHERE id=$1`,
          [entityId],
        )
      ).rows[0];
      if (!review || review.user_id !== auth.sub) {
        throw new ApiError(404, "UPLOAD_TARGET_NOT_FOUND", "Upload target was not found.");
      }
      return { auth, entityType, entityId };
    }
    case "CATALOG_SOURCE": {
      const catalog = (
        await db.query<{ id: string; business_id: string }>(
          `SELECT id, business_id FROM business_catalogs WHERE id=$1`,
          [entityId],
        )
      ).rows[0];
      if (!catalog) {
        throw new ApiError(404, "UPLOAD_TARGET_NOT_FOUND", "Upload target was not found.");
      }
      const allowed = await actorHasBusinessPermission(
        db,
        auth.sub,
        catalog.business_id,
        "business.update",
      );
      if (!allowed) {
        throw new ApiError(404, "UPLOAD_TARGET_NOT_FOUND", "Upload target was not found.");
      }
      return {
        auth,
        entityType,
        entityId,
        businessId: catalog.business_id,
      };
    }
    case "PLACE": {
      const place = (
        await db.query<{ id: string }>(`SELECT id FROM places WHERE id=$1`, [entityId])
      ).rows[0];
      if (!place) {
        throw new ApiError(404, "UPLOAD_TARGET_NOT_FOUND", "Upload target was not found.");
      }
      const linked = (
        await db.query<{ business_id: string }>(
          `SELECT DISTINCT business_id FROM (
             SELECT bl.business_id
               FROM business_locations bl
              WHERE bl.place_id=$1 AND bl.deleted_at IS NULL
             UNION
             SELECT pc.business_id
               FROM place_claims pc
              WHERE pc.place_id=$1 AND pc.status='APPROVED'
           ) linked`,
          [entityId],
        )
      ).rows;
      for (const row of linked) {
        if (
          await actorHasBusinessPermission(
            db,
            auth.sub,
            row.business_id,
            "business.update",
          )
        ) {
          return {
            auth,
            entityType,
            entityId,
            businessId: row.business_id,
          };
        }
      }
      throw new ApiError(404, "UPLOAD_TARGET_NOT_FOUND", "Upload target was not found.");
    }
    default: {
      const _exhaustive: never = entityType;
      throw new ApiError(400, "UNSUPPORTED_ENTITY_TYPE", `Unsupported entity type: ${_exhaustive}`);
    }
  }
}
