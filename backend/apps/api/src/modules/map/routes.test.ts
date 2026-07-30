import { afterEach, describe, expect, it, vi } from "vitest";

const configState = vi.hoisted(() => ({
  AMAP_WEB_KEY: undefined as string | undefined,
  AMAP_SECURITY_CODE: undefined as string | undefined,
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
    AMAP_BASE_URL: "https://restapi.amap.com",
    get AMAP_WEB_KEY() {
      return configState.AMAP_WEB_KEY;
    },
    get AMAP_SECURITY_CODE() {
      return configState.AMAP_SECURITY_CODE;
    },
  },
  corsOrigins: new Set(["http://localhost:3000", "http://localhost:3002"]),
  cognitoClientIds: ["test-client"],
}));

vi.mock("../../database/pool.js", () => ({
  pool: {
    query: vi.fn(async () => ({ rows: [{ "?column?": 1 }] })),
    end: vi.fn(),
  },
  inTransaction: vi.fn(),
}));

describe("GET /api/v1/map/config", () => {
  afterEach(() => {
    configState.AMAP_WEB_KEY = undefined;
    configState.AMAP_SECURITY_CODE = undefined;
    vi.resetModules();
  });

  it("is public and reports disabled when keys are unset", async () => {
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({ method: "GET", url: "/api/v1/map/config" });
    expect(response.statusCode).toBe(200);
    expect(response.json()).toEqual({
      data: { enabled: false, webKey: null, securityCode: null },
    });
    await app.close();
  });

  it("returns web key and security code when configured", async () => {
    configState.AMAP_WEB_KEY = "web-key-test";
    configState.AMAP_SECURITY_CODE = "security-code-test";
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({ method: "GET", url: "/api/v1/map/config" });
    expect(response.statusCode).toBe(200);
    expect(response.json()).toEqual({
      data: {
        enabled: true,
        webKey: "web-key-test",
        securityCode: "security-code-test",
      },
    });
    await app.close();
  });
});
