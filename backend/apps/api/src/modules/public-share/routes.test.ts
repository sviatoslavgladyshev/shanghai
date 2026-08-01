import { afterEach, beforeAll, describe, expect, it, vi } from "vitest";
import { ApiError } from "../../lib/errors.js";

const poolQuery = vi.hoisted(() => vi.fn());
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
  corsOrigins: new Set(["http://localhost:3000", "http://localhost:3002"]),
  cognitoClientIds: ["test-client"],
}));

vi.mock("../../database/pool.js", () => ({
  pool: { query: (...args: unknown[]) => poolQuery(...args), end: vi.fn() },
  inTransaction: vi.fn(),
}));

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
const couponActive = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const couponDraft = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const businessA = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
const businessB = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";

function activeCoupon(overrides: Record<string, unknown> = {}) {
  const now = Date.now();
  return {
    id: couponActive,
    business_id: businessA,
    share_token: null,
    title: { en: "Tea" },
    code: "SECRET-CODE",
    status: "ACTIVE",
    active: true,
    discount_percentage: 20,
    discount_minor: null,
    currency: "CNY",
    starts_at: new Date(now - 86400000),
    expires_at: new Date(now + 86400000 * 30),
    business_name: "Demo Cafe",
    business_status: "ACTIVE",
    ...overrides,
  };
}

describe("public share helpers", () => {
  let testables: typeof import("./routes.js").__testables;

  beforeAll(async () => {
    ({ __testables: testables } = await import("./routes.js"));
  });

  it("builds an ICS payload with booking details", () => {
    const ics = testables.buildBookingIcs({
      id: "11111111-1111-4111-8111-111111111111",
      status: "CONFIRMED",
      confirmation_code: "AT-ABCDEF12",
      timezone: "Asia/Shanghai",
      starts_at: new Date("2026-08-01T10:00:00.000Z"),
      ends_at: new Date("2026-08-01T11:00:00.000Z"),
      party_size: 2,
      share_token: "tok",
      business_name: "Demo Cafe",
      location_name: "Nanjing Rd",
      location_address: "100 Nanjing Rd",
    });
    expect(ics).toContain("BEGIN:VCALENDAR");
    expect(ics).toContain("SUMMARY:Ateno · Demo Cafe");
    expect(ics).toContain("AT-ABCDEF12");
    expect(ics).toContain("LOCATION:100 Nanjing Rd");
  });

  it("builds public web URLs from PUBLIC_WEB_BASE_URL", () => {
    expect(testables.bookingShareUrl("abc")).toBe("http://localhost:3002/b/abc");
    expect(testables.couponShareUrl("xyz")).toBe("http://localhost:3002/c/xyz");
  });

  it("builds coupon share text with details and public URL", () => {
    const text = testables.couponShareText({
      title: "Tea ceremony",
      businessName: "Yuyuan Cloud Tea House",
      discountLabel: "−20%",
      code: "AT-TEA-20",
      expiresLabel: "27 августа 2026",
      shareUrl: "http://localhost:3002/c/xyz",
    });
    expect(text).toContain("Yuyuan Cloud Tea House");
    expect(text).toContain("−20% · Tea ceremony");
    expect(text).toContain("Код: AT-TEA-20");
    expect(text).toContain("http://localhost:3002/c/xyz");
  });

  it("mints URL-safe opaque tokens", () => {
    const token = testables.mintShareToken();
    expect(token.length).toBeGreaterThanOrEqual(16);
    expect(token).toMatch(/^[A-Za-z0-9_-]+$/);
  });

  it("treats inactive coupons as not publicly shareable", () => {
    expect(
      testables.isCouponPubliclyShareable(
        activeCoupon({ status: "DRAFT", active: false }),
      ),
    ).toBe(false);
    expect(testables.isCouponPubliclyShareable(activeCoupon())).toBe(true);
  });
});

describe("POST /coupons/:couponId/share authorization", () => {
  afterEach(() => {
    authState.user = null;
    poolQuery.mockReset();
    vi.resetModules();
  });

  async function share(couponId: string) {
    const { buildApp } = await import("../../app.js");
    const app = await buildApp();
    const response = await app.inject({
      method: "POST",
      url: `/api/v1/coupons/${couponId}/share`,
    });
    await app.close();
    return response;
  }

  it("rejects unauthenticated coupon-share requests", async () => {
    const response = await share(couponActive);
    expect(response.statusCode).toBe(401);
  });

  it("returns 404 for nonexistent coupon", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery.mockResolvedValueOnce({ rows: [] });
    const response = await share(couponActive);
    expect(response.statusCode).toBe(404);
    expect(response.json().error?.code ?? response.json().code).toBe(
      "COUPON_NOT_FOUND",
    );
  });

  it("returns 404 when sharing another business's draft coupon", async () => {
    authState.user = { sub: userB, username: "b", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({
        rows: [
          activeCoupon({
            id: couponDraft,
            business_id: businessA,
            status: "DRAFT",
            active: false,
            code: "HIDDEN-DRAFT",
          }),
        ],
      })
      .mockResolvedValueOnce({ rows: [] }); // no membership
    const response = await share(couponDraft);
    expect(response.statusCode).toBe(404);
    expect(JSON.stringify(response.json())).not.toContain("HIDDEN-DRAFT");
  });

  it("returns 404 for inactive coupon without business permission", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({
        rows: [activeCoupon({ status: "PAUSED", active: false, code: "PAUSED-1" })],
      })
      .mockResolvedValueOnce({ rows: [] });
    const response = await share(couponActive);
    expect(response.statusCode).toBe(404);
    expect(JSON.stringify(response.json())).not.toContain("PAUSED-1");
  });

  it("allows authenticated user to share a publicly active coupon", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({ rows: [activeCoupon()] })
      .mockResolvedValueOnce({ rows: [] }) // not a manager
      .mockResolvedValueOnce({
        rows: [{ share_token: "minted-token-abcdefghijklmnopqrst" }],
      });
    const response = await share(couponActive);
    expect(response.statusCode).toBe(200);
    const body = response.json().data;
    expect(body.shareUrl).toContain("/c/");
    expect(body.shareText).toContain("SECRET-CODE");
  });

  it("allows business manager to share their coupon and see the code", async () => {
    authState.user = { sub: userA, username: "a", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({
        rows: [
          activeCoupon({
            id: couponDraft,
            status: "DRAFT",
            active: false,
            code: "MGR-CODE",
            share_token: "existing-manager-token-xxxxxx",
          }),
        ],
      })
      .mockResolvedValueOnce({ rows: [{ business_role: "manager" }] });
    const response = await share(couponDraft);
    expect(response.statusCode).toBe(200);
    expect(response.json().data.shareText).toContain("MGR-CODE");
    expect(response.json().data.token).toBe("existing-manager-token-xxxxxx");
  });

  it("does not let staff of business B mint shares for business A coupons", async () => {
    authState.user = { sub: userB, username: "b", role: "USER" };
    poolQuery
      .mockResolvedValueOnce({
        rows: [
          activeCoupon({
            status: "DRAFT",
            active: false,
            business_id: businessA,
            code: "A-ONLY",
          }),
        ],
      })
      .mockResolvedValueOnce({ rows: [] }); // membership lookup for business A fails
    const response = await share(couponActive);
    expect(response.statusCode).toBe(404);
  });
});
