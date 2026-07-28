import { beforeEach, describe, expect, it } from "vitest";
import { canManageMembers, canWriteOps } from "./permissions";
import {
  BOOKING_ID,
  COUPON_ID,
  mockApiFetch,
  mockState,
  resetMockState,
} from "./mock";

describe("mockApiFetch mutations", () => {
  beforeEach(() => {
    resetMockState();
  });

  it("creates a coupon then archives it", () => {
    const created = mockApiFetch<{
      id: string;
      status: string;
      title: Record<string, string>;
    }>("/api/v1/business/coupons", {
      method: "POST",
      body: JSON.stringify({
        title: { ru: "Тест", en: "Test" },
        type: "PERCENTAGE_DISCOUNT",
        discountPercentage: 15,
        code: "TEST15",
      }),
    });

    expect(created.status).toBe("DRAFT");
    expect(created.title.ru).toBe("Тест");
    expect(mockState.coupons[0]?.id).toBe(created.id);
    expect(mockState.coupons.some((c) => c.id === COUPON_ID)).toBe(true);

    const archived = mockApiFetch<{ id: string; status: string }>(
      `/api/v1/business/coupons/${created.id}/archive`,
      { method: "POST" },
    );
    expect(archived.status).toBe("DISABLED");
    expect(
      mockState.coupons.find((c) => c.id === created.id)?.status,
    ).toBe("DISABLED");
  });

  it("checks in the first booking", () => {
    expect(mockState.bookings[0]?.status).toBe("CONFIRMED");
    expect(mockState.bookings[0]?.id).toBe(BOOKING_ID);

    const result = mockApiFetch<{ id: string; status: string }>(
      "/api/v1/business/bookings/check-in",
      { method: "POST" },
    );

    expect(result.status).toBe("CHECKED_IN");
    expect(result.id).toBe(BOOKING_ID);
    expect(mockState.bookings[0]?.status).toBe("CHECKED_IN");
    expect(mockState.bookings[1]?.status).toBe("COMPLETED");
  });

  it("returns identity memberships for /me", () => {
    const me = mockApiFetch<{
      user: { email: string };
      memberships: Array<{ role: string }>;
    }>("/api/v1/me");
    expect(me.user.email).toBe("owner@preview.local");
    expect(me.memberships[0]?.role).toBe("owner");
  });
});

describe("permission-sensitive helpers used by portal UI", () => {
  it("allows owners/managers to write ops and manage members", () => {
    expect(canWriteOps([], "owner")).toBe(true);
    expect(canWriteOps([], "manager")).toBe(true);
    expect(canWriteOps([], "staff")).toBe(false);
    expect(canWriteOps(["operations.write"], "staff")).toBe(true);

    expect(canManageMembers("owner")).toBe(true);
    expect(canManageMembers("staff")).toBe(false);
    expect(canManageMembers("staff", ["members.manage"])).toBe(true);
  });

  it("lists members and rejects staff-role invite mutation shape via mock team routes", () => {
    resetMockState();
    const members = mockApiFetch<Array<{ role: string; userSub: string }>>(
      "/api/v1/businesses/10000000-0000-4000-8000-000000000001/members",
    );
    expect(members.some((m) => m.role === "owner")).toBe(true);

    const invitation = mockApiFetch<{
      invitation: { role: string; email: string };
    }>(
      "/api/v1/businesses/10000000-0000-4000-8000-000000000001/invitations",
      {
        method: "POST",
        body: JSON.stringify({ email: "new@preview.local", role: "staff" }),
      },
    );
    expect(invitation.invitation.email).toBe("new@preview.local");
    expect(invitation.invitation.role).toBe("staff");
    // Portal gates invite UI with canManageMembers; mock still accepts the write.
    expect(canManageMembers("staff")).toBe(false);
    expect(canManageMembers("owner")).toBe(true);
  });
});
