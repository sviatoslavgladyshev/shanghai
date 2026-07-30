export type BusinessRole = "owner" | "admin" | "manager" | "staff" | "viewer";

/** Mirrors backend `commerce/permissions.ts` for portal UI gating. */
export type BusinessPermission =
  | "business.read"
  | "business.update"
  | "bookings.manage"
  | "conversations.manage"
  | "coupons.manage"
  | "members.manage"
  | "ownership.transfer"
  | "business.delete"
  | "billing.manage";

export const ROLE_PERMISSIONS: Record<BusinessRole, readonly BusinessPermission[]> =
  {
    owner: [
      "business.read",
      "business.update",
      "bookings.manage",
      "conversations.manage",
      "coupons.manage",
      "members.manage",
      "ownership.transfer",
      "business.delete",
      "billing.manage",
    ],
    admin: [
      "business.read",
      "business.update",
      "bookings.manage",
      "conversations.manage",
      "coupons.manage",
      "members.manage",
    ],
    manager: [
      "business.read",
      "business.update",
      "bookings.manage",
      "conversations.manage",
      "coupons.manage",
    ],
    staff: ["business.read", "bookings.manage", "conversations.manage"],
    viewer: ["business.read"],
  };

export function permissionsForRole(role?: BusinessRole): string[] {
  if (!role) return [];
  return [...ROLE_PERMISSIONS[role]];
}

export function hasPermission(
  permissions: string[],
  required?: string | string[],
): boolean {
  if (!required) return true;
  if (permissions.includes("*")) return true;
  const needed = Array.isArray(required) ? required : [required];
  return needed.some((permission) => permissions.includes(permission));
}

/** True when the user can create/edit/archive operational entities. */
export function canWriteOps(permissions: string[], role?: string) {
  return (
    hasPermission(permissions, ["*", "operations.write", "business.update"]) ||
    role === "owner" ||
    role === "admin" ||
    role === "manager"
  );
}

/** True when the user can invite, edit, or remove team members. */
export function canManageMembers(role?: string, permissions: string[] = []) {
  return (
    role === "owner" ||
    role === "admin" ||
    hasPermission(permissions, ["*", "members.manage"])
  );
}

/** Roles the current user is allowed to grant when inviting or editing. */
export function grantableRoles(role?: string): BusinessRole[] {
  if (role === "owner") return ["admin", "manager", "staff", "viewer"];
  return ["manager", "staff", "viewer"];
}
