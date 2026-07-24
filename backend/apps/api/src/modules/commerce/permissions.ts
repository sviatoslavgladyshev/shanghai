export type BusinessRole = "owner" | "admin" | "manager" | "staff" | "viewer";
export type BusinessPermission =
  | "business.read" | "business.update" | "bookings.manage"
  | "conversations.manage" | "coupons.manage" | "members.manage"
  | "ownership.transfer" | "business.delete" | "billing.manage";
export const rolePermissions: Record<BusinessRole, ReadonlySet<BusinessPermission>> = {
  owner:new Set(["business.read","business.update","bookings.manage","conversations.manage",
    "coupons.manage","members.manage","ownership.transfer","business.delete","billing.manage"]),
  admin:new Set(["business.read","business.update","bookings.manage","conversations.manage","coupons.manage","members.manage"]),
  manager:new Set(["business.read","business.update","bookings.manage","conversations.manage","coupons.manage"]),
  staff:new Set(["business.read","bookings.manage","conversations.manage"]),
  viewer:new Set(["business.read"])
};
