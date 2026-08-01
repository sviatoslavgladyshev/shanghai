import { beforeEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "../../lib/errors.js";
import type { FastifyRequest } from "fastify";

const query = vi.fn();

vi.mock("../../plugins/auth.js", () => ({
  requireUser: (request: FastifyRequest) => {
    if (!request.auth) {
      throw new ApiError(401, "AUTH_REQUIRED", "Authentication is required.");
    }
    return request.auth;
  },
}));

import { assertCanModifyUploadEntity } from "./authorize.js";
import type { Queryable } from "../commerce/support.js";

function authRequest(sub: string): FastifyRequest {
  return { auth: { sub, username: "u", role: "USER" } } as FastifyRequest;
}

describe("assertCanModifyUploadEntity", () => {
  const db = { query } as unknown as Queryable;

  beforeEach(() => {
    query.mockReset();
  });

  it("allows review owner", async () => {
    const reviewId = "11111111-1111-4111-8111-111111111111";
    const userId = "22222222-2222-4222-8222-222222222222";
    query.mockResolvedValueOnce({
      rows: [{ id: reviewId, user_id: userId }],
    });
    const access = await assertCanModifyUploadEntity(
      db,
      authRequest(userId),
      "REVIEW",
      reviewId,
    );
    expect(access.entityId).toBe(reviewId);
  });

  it("rejects upload to another user's review with generic 404", async () => {
    const reviewId = "11111111-1111-4111-8111-111111111111";
    query.mockResolvedValueOnce({
      rows: [{ id: reviewId, user_id: "33333333-3333-4333-8333-333333333333" }],
    });
    await expect(
      assertCanModifyUploadEntity(
        db,
        authRequest("22222222-2222-4222-8222-222222222222"),
        "REVIEW",
        reviewId,
      ),
    ).rejects.toMatchObject({
      statusCode: 404,
      code: "UPLOAD_TARGET_NOT_FOUND",
    });
  });

  it("allows catalog upload for business member with business.update", async () => {
    const catalogId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    const businessId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
    const userId = "22222222-2222-4222-8222-222222222222";
    query
      .mockResolvedValueOnce({ rows: [{ id: catalogId, business_id: businessId }] })
      .mockResolvedValueOnce({ rows: [{ business_role: "owner" }] });
    const access = await assertCanModifyUploadEntity(
      db,
      authRequest(userId),
      "CATALOG_SOURCE",
      catalogId,
    );
    expect(access.businessId).toBe(businessId);
  });

  it("rejects staff of another business uploading to a catalog (404)", async () => {
    const catalogId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    const businessId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
    query
      .mockResolvedValueOnce({ rows: [{ id: catalogId, business_id: businessId }] })
      .mockResolvedValueOnce({ rows: [] });
    await expect(
      assertCanModifyUploadEntity(
        db,
        authRequest("22222222-2222-4222-8222-222222222222"),
        "CATALOG_SOURCE",
        catalogId,
      ),
    ).rejects.toMatchObject({
      statusCode: 404,
      code: "UPLOAD_TARGET_NOT_FOUND",
    });
  });

  it("rejects viewer role without business.update on catalog", async () => {
    const catalogId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    const businessId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
    query
      .mockResolvedValueOnce({ rows: [{ id: catalogId, business_id: businessId }] })
      .mockResolvedValueOnce({ rows: [{ business_role: "viewer" }] });
    await expect(
      assertCanModifyUploadEntity(
        db,
        authRequest("22222222-2222-4222-8222-222222222222"),
        "CATALOG_SOURCE",
        catalogId,
      ),
    ).rejects.toMatchObject({ statusCode: 404, code: "UPLOAD_TARGET_NOT_FOUND" });
  });

  it("rejects nonexistent catalog", async () => {
    query.mockResolvedValueOnce({ rows: [] });
    await expect(
      assertCanModifyUploadEntity(
        db,
        authRequest("22222222-2222-4222-8222-222222222222"),
        "CATALOG_SOURCE",
        "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
      ),
    ).rejects.toMatchObject({ statusCode: 404, code: "UPLOAD_TARGET_NOT_FOUND" });
  });

  it("allows place upload when actor manages a linked business", async () => {
    const placeId = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
    const businessId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
    const userId = "22222222-2222-4222-8222-222222222222";
    query
      .mockResolvedValueOnce({ rows: [{ id: placeId }] })
      .mockResolvedValueOnce({ rows: [{ business_id: businessId }] })
      .mockResolvedValueOnce({ rows: [{ business_role: "admin" }] });
    const access = await assertCanModifyUploadEntity(
      db,
      authRequest(userId),
      "PLACE",
      placeId,
    );
    expect(access.businessId).toBe(businessId);
  });

  it("rejects place upload when actor has no linked business permission", async () => {
    const placeId = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
    query
      .mockResolvedValueOnce({ rows: [{ id: placeId }] })
      .mockResolvedValueOnce({ rows: [{ business_id: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb" }] })
      .mockResolvedValueOnce({ rows: [] });
    await expect(
      assertCanModifyUploadEntity(
        db,
        authRequest("22222222-2222-4222-8222-222222222222"),
        "PLACE",
        placeId,
      ),
    ).rejects.toMatchObject({ statusCode: 404, code: "UPLOAD_TARGET_NOT_FOUND" });
  });

  it("does not grant platform-admin implicit upload access", async () => {
    query.mockResolvedValueOnce({ rows: [] });
    await expect(
      assertCanModifyUploadEntity(
        db,
        {
          auth: {
            sub: "99999999-9999-4999-8999-999999999999",
            username: "admin",
            role: "PLATFORM_ADMIN",
          },
        } as FastifyRequest,
        "CATALOG_SOURCE",
        "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
      ),
    ).rejects.toMatchObject({ statusCode: 404, code: "UPLOAD_TARGET_NOT_FOUND" });
  });
});
