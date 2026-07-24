import { describe, expect, it } from "vitest";
import { assertBookingTransition, calculateCouponDiscount, isInsideQuietHours } from "./commerce-rules.js";

describe("coupon pricing", () => {
  it("calculates integer percentages", () =>
    expect(calculateCouponDiscount({ subtotalMinor: 999, percentage: 15 })).toBe(149));
  it("caps percentage discounts", () =>
    expect(calculateCouponDiscount({ subtotalMinor: 10_000, percentage: 50, maximumMinor: 2_000 })).toBe(2_000));
  it("uses integer fixed discounts", () =>
    expect(calculateCouponDiscount({ subtotalMinor: 10_000, fixedMinor: 1_500 })).toBe(1_500));
  it("never creates a negative total", () =>
    expect(calculateCouponDiscount({ subtotalMinor: 500, fixedMinor: 5_000 })).toBe(500));
});

describe("booking transitions", () => {
  it.each([["PENDING", "CANCELLED_BY_CUSTOMER"], ["CONFIRMED", "CANCELLED_BY_CUSTOMER"]])(
    "allows customer %s -> %s", (current, next) =>
      expect(() => assertBookingTransition(current, next, "CUSTOMER")).not.toThrow(),
  );
  it("rejects customer completion", () =>
    expect(() => assertBookingTransition("CONFIRMED", "COMPLETED", "CUSTOMER")).toThrow());
  it.each([
    ["PENDING", "CONFIRMED"], ["PENDING", "REJECTED"], ["CONFIRMED", "CHECKED_IN"],
    ["CHECKED_IN", "COMPLETED"], ["CONFIRMED", "NO_SHOW"],
  ])("allows business %s -> %s", (current, next) =>
    expect(() => assertBookingTransition(current, next, "BUSINESS")).not.toThrow());
  it("rejects reopening completion", () =>
    expect(() => assertBookingTransition("COMPLETED", "CONFIRMED", "BUSINESS")).toThrow());
});

describe("quiet hours", () => {
  it("handles same-day windows", () => {
    expect(isInsideQuietHours(22 * 60, 21 * 60, 23 * 60)).toBe(true);
    expect(isInsideQuietHours(12 * 60, 21 * 60, 23 * 60)).toBe(false);
  });
  it("handles midnight windows", () => {
    expect(isInsideQuietHours(23 * 60, 22 * 60, 7 * 60)).toBe(true);
    expect(isInsideQuietHours(6 * 60, 22 * 60, 7 * 60)).toBe(true);
    expect(isInsideQuietHours(12 * 60, 22 * 60, 7 * 60)).toBe(false);
  });
});
