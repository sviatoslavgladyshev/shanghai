import type { BusinessRole } from "@/lib/business-context";

/** True when the user can create/edit/archive operational entities. */
export function canWriteOps(permissions: string[], role?: string) {
  return (
    permissions.includes("*") ||
    permissions.includes("operations.write") ||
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
    permissions.includes("*") ||
    permissions.includes("members.manage")
  );
}

/** Roles the current user is allowed to grant when inviting or editing. */
export function grantableRoles(role?: string): BusinessRole[] {
  if (role === "owner") return ["admin", "manager", "staff", "viewer"];
  return ["manager", "staff", "viewer"];
}
