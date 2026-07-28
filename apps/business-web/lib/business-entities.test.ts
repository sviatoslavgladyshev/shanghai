import { describe, expect, it } from "vitest";
import {
  customerActivityLabel,
  deriveCustomerActivity,
  normalizeCustomer,
  normalizeLocation,
} from "./business-entities";

describe("normalizeLocation", () => {
  it("maps human-facing location fields", () => {
    expect(
      normalizeLocation({
        id: "loc-1",
        name: "Главный зал",
        address: "Shanghai",
        capacity: 40,
        slotIntervalMinutes: 30,
      }),
    ).toEqual({
      id: "loc-1",
      name: "Главный зал",
      address: "Shanghai",
      capacity: 40,
      timezone: null,
      slotIntervalMinutes: 30,
    });
  });
});

describe("normalizeCustomer", () => {
  it("accepts mock and backend field names", () => {
    expect(
      normalizeCustomer({
        id: "c1",
        display_name: "Demo",
        email: "a@b.c",
        bookings_count: 2,
      })?.bookingsCount,
    ).toBe(2);
    expect(
      normalizeCustomer({
        customerSub: "c2",
        name: "Traveler",
        bookings: 3,
        lastBookingAt: "2026-07-28T00:00:00.000Z",
      })?.name,
    ).toBe("Traveler");
  });

  it("derives activity from bookings", () => {
    expect(
      customerActivityLabel(
        deriveCustomerActivity({
          id: "1",
          name: "A",
          bookingsCount: 1,
        }),
      ),
    ).toBe("Новый");
    expect(
      customerActivityLabel(
        deriveCustomerActivity({
          id: "2",
          name: "B",
          bookingsCount: 5,
        }),
      ),
    ).toBe("Постоянный");
  });
});
