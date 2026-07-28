import { describe, expect, it } from "vitest";
import {
  formatCouponStatus,
  formatCouponType,
  formatCurrencyFromMinorUnits,
  formatDuration,
  formatTimezone,
  majorToMinor,
} from "./format-business";

describe("format-business", () => {
  it("formats currency from minor units", () => {
    expect(formatCurrencyFromMinorUnits(16800, "CNY")).toContain("168");
  });
  it("formats duration", () => {
    expect(formatDuration(60)).toBe("1 ч");
    expect(formatDuration(90)).toBe("1 ч 30 мин");
  });
  it("formats timezone and coupon labels", () => {
    expect(formatTimezone("Asia/Shanghai")).toContain("Шанхай");
    expect(formatCouponType("PERCENTAGE_DISCOUNT")).toBe("Процентная скидка");
    expect(formatCouponStatus("ACTIVE")).toBe("Активен");
  });
  it("converts major to minor", () => {
    expect(majorToMinor("168")).toBe(16800);
  });
});
