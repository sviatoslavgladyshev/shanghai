import type { RuntimeConfig } from "../runtime-config";
import { TEA_HOUSE_ID, OWNER_SUB } from "./fixtures";
import { apiPath, parseBody, queryParams, type MockHandler } from "./helpers";
import { handleBookings } from "./handlers/bookings";
import { handleCatalog } from "./handlers/catalog";
import { handleCoupons } from "./handlers/coupons";
import { handleCustomers } from "./handlers/customers";
import { handleIdentity } from "./handlers/identity";
import { handleLocations } from "./handlers/locations";
import { handleMessages } from "./handlers/messages";
import { handleNotifications } from "./handlers/notifications";
import { handleScan } from "./handlers/scan";
import { handleServices } from "./handlers/services";
import { handleTeam } from "./handlers/team";
import { mockState } from "./state";

/** Handler order matches the original monolithic mock-api routing. */
const handlers: MockHandler[] = [
  handleIdentity,
  handleTeam,
  handleCustomers,
  handleServices,
  handleLocations,
  handleBookings,
  handleMessages,
  handleCoupons,
  handleNotifications,
  handleCatalog,
  handleScan,
];

/** Resolve fixture data for business portal UI preview (authMode=mock). */
export function mockApiFetch<T>(
  pathOrUrl: string,
  init?: RequestInit,
  config?: RuntimeConfig,
): T {
  const method = (init?.method ?? "GET").toUpperCase();
  const path = apiPath(pathOrUrl);
  const params = queryParams(pathOrUrl);
  const body = parseBody(init);
  const businessId = config?.businessId ?? TEA_HOUSE_ID;

  const ctx = { method, path, params, body, businessId };
  for (const handler of handlers) {
    const result = handler(ctx);
    if (result !== undefined) {
      return result as T;
    }
  }

  // Default empty success for unhandled UI mutations.
  if (method !== "GET") {
    return { ok: true } as T;
  }
  return [] as T;
}

export const MOCK_ACCESS_TOKEN = "preview-mock-access-token";
export const MOCK_ID_TOKEN_PAYLOAD = {
  sub: OWNER_SUB,
  email: mockState.identity.user.email,
  "cognito:username": "preview-owner",
};

export { resetMockState, mockState } from "./state";
export { TEA_HOUSE_ID, COUPON_ID, BOOKING_ID } from "./fixtures";
