import { describe, expect, it, vi } from "vitest";

vi.mock("./config.js", () => ({
  config: {
    NODE_ENV: "test", PORT: 8080, LOG_LEVEL: "silent",
    DATABASE_URL: "postgres://unused", CORS_ORIGINS: "http://localhost:3000",
    PUBLIC_WEB_BASE_URL: "http://localhost:3002",
    S3_REGION: "ap-east-1", S3_BUCKET: "test", S3_FORCE_PATH_STYLE: false,
    AMAP_BASE_URL: "https://restapi.amap.com"
  },
  corsOrigins: new Set(["http://localhost:3000", "http://localhost:3002"]),
  cognitoClientIds: ["test-client"]
}));
vi.mock("./database/pool.js", () => ({
  pool: { query: vi.fn(async () => ({ rows: [{ "?column?": 1 }] })), end: vi.fn() },
  inTransaction: vi.fn()
}));

describe("health", () => {
  it("returns a response envelope", async () => {
    const { buildApp } = await import("./app.js");
    const app = await buildApp();
    const response = await app.inject({ method: "GET", url: "/api/v1/health" });
    expect(response.statusCode).toBe(200);
    expect(response.json()).toEqual({ data: { status: "ok" } });
    await app.close();
  });
  it("rejects a protected request without an Authorization header", async () => {
    const { buildApp } = await import("./app.js");
    const app = await buildApp();
    const response = await app.inject({ method: "GET", url: "/api/v1/me" });
    expect(response.statusCode).toBe(401);
    const body = response.json();
    expect(body.error?.code ?? body.code).toBe("AUTH_REQUIRED");
    await app.close();
  });
  it("rejects a malformed bearer header", async () => {
    const { buildApp } = await import("./app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "GET", url: "/api/v1/me",
      headers: { authorization: "Basic abc" }
    });
    expect(response.statusCode).toBe(401);
    const body = response.json();
    expect(body.error?.code ?? body.code).toBe("INVALID_ACCESS_TOKEN");
    await app.close();
  });
});
