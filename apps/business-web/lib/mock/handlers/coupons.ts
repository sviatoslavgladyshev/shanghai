import { isoDaysFromNow, type MockCoupon } from "../fixtures";
import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleCoupons: MockHandler = ({ method, path, body }) => {
  if (method === "GET" && path.startsWith("/business/coupons")) {
    if (path.includes("/lookup") || path.includes("/by-code/")) {
      return { ...mockState.coupons[0], canRedeem: true, code: "AT-COUPON1" };
    }
    return mockState.coupons;
  }
  if (method === "POST" && path === "/business/coupons") {
    const created: MockCoupon = {
      id: `50000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Новый купон" },
      status: "DRAFT",
      type: String(body.type ?? "PERCENTAGE_DISCOUNT"),
      starts_at: String(body.startsAt ?? isoDaysFromNow(0)),
      expires_at: String(body.expiresAt ?? isoDaysFromNow(30)),
      discount_percentage:
        body.discountPercentage !== undefined
          ? Number(body.discountPercentage)
          : null,
      discount_minor:
        body.discountMinor !== undefined ? Number(body.discountMinor) : null,
      currency: String(body.currency ?? "CNY"),
      code: body.code ? String(body.code) : null,
      total_redemption_limit: body.totalRedemptionLimit
        ? Number(body.totalRedemptionLimit)
        : null,
    };
    mockState.coupons = [created, ...mockState.coupons];
    return created;
  }
  if (method === "PATCH" && path.match(/^\/business\/coupons\/[^/]+$/)) {
    const id = path.split("/")[3];
    mockState.coupons = mockState.coupons.map((c) => {
      if (c.id !== id) return c;
      return {
        ...c,
        title: (body.title as Record<string, string>) ?? c.title,
        type: body.type !== undefined ? String(body.type) : c.type,
        status: body.status !== undefined ? String(body.status) : c.status,
        starts_at:
          body.startsAt !== undefined ? String(body.startsAt) : c.starts_at,
        expires_at:
          body.expiresAt !== undefined ? String(body.expiresAt) : c.expires_at,
        discount_percentage:
          body.discountPercentage !== undefined
            ? (body.discountPercentage as number | null)
            : c.discount_percentage,
        discount_minor:
          body.discountMinor !== undefined
            ? (body.discountMinor as number | null)
            : c.discount_minor,
        currency:
          body.currency !== undefined ? String(body.currency) : c.currency,
        code: body.code !== undefined ? String(body.code) : c.code,
        total_redemption_limit:
          body.totalRedemptionLimit !== undefined
            ? Number(body.totalRedemptionLimit)
            : c.total_redemption_limit,
      };
    });
    return mockState.coupons.find((c) => c.id === id);
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/coupons\/[^/]+\/(activate|pause|archive|resume)$/)
  ) {
    const parts = path.split("/");
    const id = parts[3];
    const actionName = parts[4];
    const nextStatus =
      actionName === "activate"
        ? "ACTIVE"
        : actionName === "pause"
          ? "PAUSED"
          : actionName === "archive"
            ? "DISABLED"
            : "ACTIVE";
    mockState.coupons = mockState.coupons.map((c) =>
      c.id === id ? { ...c, status: nextStatus } : c,
    );
    return mockState.coupons.find((c) => c.id === id);
  }
  if (method === "POST" && path === "/business/coupons/redeem") {
    return { ok: true, coupon: mockState.coupons[0] };
  }

  return undefined;
};
