import { describe, expect, it } from "vitest";
import {
  isOpenNow,
  parseAmapOpeningHours,
} from "./amap-opening-hours.js";

describe("parseAmapOpeningHours", () => {
  it("parses weekday range with Chinese labels", () => {
    const slots = parseAmapOpeningHours("周一至周五 09:00-18:00");
    expect(slots).toHaveLength(5);
    expect(slots[0]).toEqual({
      weekday: 1,
      opensAt: "09:00",
      closesAt: "18:00",
    });
    expect(slots.at(-1)?.weekday).toBe(5);
  });

  it("parses every-day and weekend segments", () => {
    const slots = parseAmapOpeningHours(
      "周一至周五 10:00-22:00;周六至周日 11:00-23:00",
    );
    expect(slots.filter((s) => s.weekday === 1)[0]?.opensAt).toBe("10:00");
    expect(slots.filter((s) => s.weekday === 6)[0]?.opensAt).toBe("11:00");
    expect(slots.filter((s) => s.weekday === 0)[0]?.closesAt).toBe("23:00");
  });

  it("treats bare time range as all week", () => {
    const slots = parseAmapOpeningHours("09:30-21:30");
    expect(slots).toHaveLength(7);
    expect(slots.every((s) => s.opensAt === "09:30")).toBe(true);
  });

  it("handles 24-hour shops", () => {
    const slots = parseAmapOpeningHours("24小时营业");
    expect(slots).toHaveLength(7);
    expect(slots[0]).toMatchObject({ opensAt: "00:00", closesAt: "23:59" });
  });

  it("falls back to default hours when empty", () => {
    const slots = parseAmapOpeningHours(null);
    expect(slots).toHaveLength(7);
    expect(slots[0]).toMatchObject({ opensAt: "09:00", closesAt: "21:00" });
  });
});

describe("isOpenNow", () => {
  it("detects open window in Shanghai timezone", () => {
    const schedules = parseAmapOpeningHours("周一至周日 09:00-21:00");
    // 2026-08-01 was a Saturday 14:00 UTC+8 → open
    const open = isOpenNow(
      schedules,
      new Date("2026-08-01T06:00:00.000Z"),
      "Asia/Shanghai",
    );
    expect(open).toBe(true);
    const closed = isOpenNow(
      schedules,
      new Date("2026-08-01T14:30:00.000Z"),
      "Asia/Shanghai",
    );
    expect(closed).toBe(false);
  });
});
