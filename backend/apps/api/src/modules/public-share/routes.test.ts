import { beforeAll, describe, expect, it, vi } from "vitest";

vi.mock("../../config.js", () => ({
  config: {
    NODE_ENV: "test",
    PUBLIC_WEB_BASE_URL: "http://localhost:3002",
  },
}));

vi.mock("../../database/pool.js", () => ({
  pool: { query: vi.fn(), end: vi.fn() },
  inTransaction: vi.fn(),
}));

vi.mock("../../plugins/auth.js", () => ({
  requireUser: vi.fn(),
}));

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
});
