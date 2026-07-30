import { afterEach, describe, expect, it, vi } from "vitest";

const configState = vi.hoisted(() => ({
  AMAP_SERVER_KEY: undefined as string | undefined,
}));

const amapMock = vi.hoisted(() => ({
  searchPlaces: vi.fn(),
  placeDetails: vi.fn(),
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
    get AMAP_SERVER_KEY() {
      return configState.AMAP_SERVER_KEY;
    },
  },
  corsOrigins: new Set(["http://localhost:3000"]),
  cognitoClientIds: ["test-client"],
}));

vi.mock("../../database/pool.js", () => ({
  pool: {
    query: vi.fn(async () => ({ rows: [] })),
    end: vi.fn(),
  },
  inTransaction: vi.fn(async (fn: (client: unknown) => unknown) =>
    fn({
      query: vi.fn(async () => ({ rows: [] })),
    }),
  ),
}));

vi.mock("../../providers/amap.js", async () => {
  const actual = await vi.importActual<typeof import("../../providers/amap.js")>(
    "../../providers/amap.js",
  );
  return {
    ...actual,
    amapProvider: amapMock,
  };
});

vi.mock("../../plugins/auth.js", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../../plugins/auth.js")>();
  return {
    ...actual,
    requireUser: () => ({
      sub: "00000000-0000-4000-8000-000000000001",
      username: "test",
      role: "USER",
    }),
  };
});

vi.mock("../commerce/support.js", () => ({
  requireBusinessPermission: vi.fn(async () => ({ role: "owner" })),
}));

describe("business amap import routes", () => {
  afterEach(() => {
    configState.AMAP_SERVER_KEY = undefined;
    amapMock.searchPlaces.mockReset();
    amapMock.placeDetails.mockReset();
    vi.resetModules();
  });

  it("returns AMAP_NOT_CONFIGURED when server key is missing", async () => {
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "GET",
      url: "/api/v1/business/amap/search?q=外滩",
    });
    expect(response.statusCode).toBe(503);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "AMAP_NOT_CONFIGURED",
    );
    await app.close();
  });

  it("returns search hits from mocked provider", async () => {
    configState.AMAP_SERVER_KEY = "test-server-key";
    amapMock.searchPlaces.mockResolvedValue([
      {
        id: "B001",
        name: "外滩",
        address: "黄浦区",
        latitude: 31.24,
        longitude: 121.49,
      },
    ]);
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "GET",
      url: "/api/v1/business/amap/search?q=外滩&city=上海",
    });
    expect(response.statusCode).toBe(200);
    expect(response.json().data[0].id).toBe("B001");
    expect(amapMock.searchPlaces).toHaveBeenCalled();
    await app.close();
  });

  it("maps provider rate-limit errors", async () => {
    configState.AMAP_SERVER_KEY = "test-server-key";
    const { AmapProviderError } = await import("../../providers/amap.js");
    amapMock.searchPlaces.mockRejectedValue(
      new AmapProviderError("limited", "AMAP_RATE_LIMITED"),
    );
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "GET",
      url: "/api/v1/business/amap/search?q=外滩",
    });
    expect(response.statusCode).toBe(429);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "AMAP_RATE_LIMITED",
    );
    await app.close();
  });

  it("returns POI detail", async () => {
    configState.AMAP_SERVER_KEY = "test-server-key";
    amapMock.placeDetails.mockResolvedValue({
      amapPoiId: "B001",
      nameZh: "外滩",
      nameEn: null,
      addressZh: "中山东一路",
      province: "上海市",
      city: "上海市",
      district: "黄浦区",
      township: null,
      street: null,
      streetNumber: null,
      longitude: 121.49,
      latitude: 31.24,
      telephone: null,
      categoryName: "景点",
      amapTypeCode: "110000",
      businessArea: null,
      postcode: null,
      openingHours: null,
      importRawVersion: "v1",
    });
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "GET",
      url: "/api/v1/business/amap/poi/B001",
    });
    expect(response.statusCode).toBe(200);
    expect(response.json().data.amapPoiId).toBe("B001");
    await app.close();
  });
});
