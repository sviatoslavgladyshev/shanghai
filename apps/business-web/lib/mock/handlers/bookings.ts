import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleBookings: MockHandler = ({ method, path, params, body }) => {
  if (
    method === "GET" &&
    (path.match(/^\/business\/bookings\/lookup/) ||
      path.match(/^\/business\/bookings\/by-code\//))
  ) {
    return mockState.bookings[0];
  }
  if (method === "GET" && path.startsWith("/business/bookings")) {
    const status = params.get("status");
    const rows = status
      ? mockState.bookings.filter((b) => b.status === status)
      : mockState.bookings;
    return rows;
  }
  if (method === "PATCH" && path.match(/^\/business\/bookings\/[^/]+\/status$/)) {
    const id = path.split("/")[3];
    mockState.bookings = mockState.bookings.map((b) =>
      b.id === id ? { ...b, status: String(body.status ?? b.status) } : b,
    );
    return mockState.bookings.find((b) => b.id === id);
  }
  if (method === "POST" && path === "/business/bookings/check-in") {
    mockState.bookings = mockState.bookings.map((b, index) =>
      index === 0 ? { ...b, status: "CHECKED_IN" } : b,
    );
    return { ...mockState.bookings[0], status: "CHECKED_IN" };
  }

  return undefined;
};
