import { afterEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "../../lib/errors.js";

const poolQuery = vi.hoisted(() => vi.fn());
const createUploadMock = vi.hoisted(() =>
  vi.fn(async (_ct: string, _size: number, ownerId: string) => ({
    key: `pending/${ownerId}/2026-07-31/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa`,
    url: "https://example.test/put",
    expiresIn: 300,
  })),
);
const verifyUploadMock = vi.hoisted(() =>
  vi.fn(async () => ({ ContentType: "image/jpeg", ContentLength: 1024 })),
);
const authState = vi.hoisted(() => ({
  user: null as null | { sub: string; username: string; role: string },
}));

vi.mock("../../config.js", () => ({
  config: {
    NODE_ENV: "test",
    PORT: 8080,
    LOG_LEVEL: "silent",
    DATABASE_URL: "postgres://unused",
    CORS_ORIGINS: "http://localhost:3000",
    PUBLIC_WEB_BASE_URL: "http://localhost:3002",
    S3_REGION: "ap-east-1",
    S3_BUCKET: "test",
    S3_FORCE_PATH_STYLE: false,
  },
  corsOrigins: new Set(["http://localhost:3000"]),
  cognitoClientIds: ["test-client"],
}));

vi.mock("../../database/pool.js", () => ({
  pool: { query: (...args: unknown[]) => poolQuery(...args), end: vi.fn() },
  inTransaction: vi.fn(),
}));

vi.mock("../../providers/storage.js", async () => {
  const actual = await vi.importActual<typeof import("../../providers/storage.js")>(
    "../../providers/storage.js",
  );
  return {
    ...actual,
    createUpload: createUploadMock,
    verifyUpload: verifyUploadMock,
  };
});

vi.mock("../../plugins/auth.js", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../../plugins/auth.js")>();
  return {
    ...actual,
    requireUser: () => {
      if (!authState.user) {
        throw new ApiError(401, "AUTH_REQUIRED", "Authentication is required.");
      }
      return authState.user;
    },
  };
});

const userA = "11111111-1111-4111-8111-111111111111";
const userB = "22222222-2222-4222-8222-222222222222";
const catalogA = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const catalogB = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const businessA = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
const businessB = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
const reviewOwned = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee";

describe("upload routes authorization", () => {
  afterEach(async () => {
    authState.user = null;
    poolQuery.mockReset();
    createUploadMock.mockClear();
    verifyUploadMock.mockClear();
    vi.resetModules();
  });

  async function inject(
    method: "POST",
    url: string,
    body?: Record<string, unknown>,
  ) {
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method,
      url,
      payload: body,
      headers: body ? { "content-type": "application/json" } : undefined,
    });
    await app.close();
    return response;
  }

  it("rejects unauthenticated upload presign", async () => {
    const response = await inject("POST", "/api/v1/uploads", {
      entityType: "CATALOG_SOURCE",
      entityId: catalogA,
      contentType: "application/pdf",
      sizeBytes: 1000,
    });
    expect(response.statusCode).toBe(401);
  });

  it("rejects unsupported entity type", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    const response = await inject("POST", "/api/v1/uploads", {
      entityType: "BUSINESS_LOGO",
      entityId: catalogA,
      contentType: "image/jpeg",
      sizeBytes: 1000,
    });
    expect(response.statusCode).toBe(400);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "VALIDATION_ERROR",
    );
    expect(createUploadMock).not.toHaveBeenCalled();
  });

  it("rejects staff uploading to another business catalog", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({ rows: [{ id: catalogB, business_id: businessB }] })
      .mockResolvedValueOnce({ rows: [] });
    const response = await inject("POST", "/api/v1/uploads", {
      entityType: "CATALOG_SOURCE",
      entityId: catalogB,
      contentType: "application/pdf",
      sizeBytes: 1000,
    });
    expect(response.statusCode).toBe(404);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "UPLOAD_TARGET_NOT_FOUND",
    );
    expect(createUploadMock).not.toHaveBeenCalled();
  });

  it("ignores forged ownership fields — only entityId is authorized", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({ rows: [{ id: catalogA, business_id: businessA }] })
      .mockResolvedValueOnce({ rows: [{ business_role: "owner" }] });
    const response = await inject("POST", "/api/v1/uploads", {
      entityType: "CATALOG_SOURCE",
      entityId: catalogA,
      businessId: businessB,
      ownerId: userB,
      contentType: "application/pdf",
      sizeBytes: 1000,
    });
    expect(response.statusCode).toBe(201);
    expect(createUploadMock).toHaveBeenCalledWith(
      "application/pdf",
      1000,
      userA,
    );
    const key = response.json().data.key as string;
    expect(key.startsWith(`pending/${userA}/`)).toBe(true);
  });

  it("allows authorized catalog upload", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({ rows: [{ id: catalogA, business_id: businessA }] })
      .mockResolvedValueOnce({ rows: [{ business_role: "manager" }] });
    const response = await inject("POST", "/api/v1/uploads", {
      entityType: "CATALOG_SOURCE",
      entityId: catalogA,
      contentType: "image/png",
      sizeBytes: 2048,
    });
    expect(response.statusCode).toBe(201);
    expect(response.json().data.url).toBeTruthy();
  });

  it("rejects complete when key belongs to another user", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    const foreignKey = `pending/${userB}/2026-07-31/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa`;
    const response = await inject("POST", "/api/v1/uploads/complete", {
      key: foreignKey,
      entityType: "REVIEW",
      entityId: reviewOwned,
      contentType: "image/jpeg",
    });
    expect(response.statusCode).toBe(400);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "INVALID_UPLOAD_KEY",
    );
  });

  it("rejects complete attaching to another user's review", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    const key = `pending/${userA}/2026-07-31/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa`;
    poolQuery.mockResolvedValueOnce({
      rows: [{ id: reviewOwned, user_id: userB }],
    });
    const response = await inject("POST", "/api/v1/uploads/complete", {
      key,
      entityType: "REVIEW",
      entityId: reviewOwned,
      contentType: "image/jpeg",
    });
    expect(response.statusCode).toBe(404);
    expect(verifyUploadMock).not.toHaveBeenCalled();
  });

  it("completes authorized review upload", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    const key = `pending/${userA}/2026-07-31/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa`;
    poolQuery
      .mockResolvedValueOnce({ rows: [{ id: reviewOwned, user_id: userA }] })
      .mockResolvedValueOnce({
        rows: [
          {
            id: "ffffffff-ffff-4fff-8fff-ffffffffffff",
            owner_id: userA,
            entity_type: "REVIEW",
            entity_id: reviewOwned,
            storage_key: key,
          },
        ],
      });
    const response = await inject("POST", "/api/v1/uploads/complete", {
      key,
      entityType: "REVIEW",
      entityId: reviewOwned,
      contentType: "image/jpeg",
    });
    expect(response.statusCode).toBe(201);
    expect(verifyUploadMock).toHaveBeenCalledWith(key);
  });
});
