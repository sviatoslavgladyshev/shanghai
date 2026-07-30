import { describe, expect, it } from "vitest";
import {
  ROLE_PERMISSIONS,
  canManageMembers,
  canWriteOps,
  grantableRoles,
  hasPermission,
  permissionsForRole,
} from "./permissions";

describe("canWriteOps", () => {
  it("allows wildcard and operations.write permissions", () => {
    expect(canWriteOps(["*"])).toBe(true);
    expect(canWriteOps(["operations.write"])).toBe(true);
    expect(canWriteOps(["business.update"])).toBe(true);
    expect(canWriteOps(["operations.read"])).toBe(false);
  });

  it("allows owner, admin, and manager roles", () => {
    expect(canWriteOps([], "owner")).toBe(true);
    expect(canWriteOps([], "admin")).toBe(true);
    expect(canWriteOps([], "manager")).toBe(true);
    expect(canWriteOps([], "staff")).toBe(false);
    expect(canWriteOps([], "viewer")).toBe(false);
  });
});

describe("canManageMembers", () => {
  it("allows owner, admin, and members.manage", () => {
    expect(canManageMembers("owner")).toBe(true);
    expect(canManageMembers("admin")).toBe(true);
    expect(canManageMembers("manager", ["members.manage"])).toBe(true);
    expect(canManageMembers("manager")).toBe(false);
  });
});

describe("grantableRoles", () => {
  it("lets owners grant admin; others cannot", () => {
    expect(grantableRoles("owner")).toEqual([
      "admin",
      "manager",
      "staff",
      "viewer",
    ]);
    expect(grantableRoles("admin")).toEqual(["manager", "staff", "viewer"]);
  });
});

describe("role section visibility", () => {
  it("mirrors backend permissions per role", () => {
    expect(permissionsForRole("viewer")).toEqual(["business.read"]);
    expect(ROLE_PERMISSIONS.staff).toContain("bookings.manage");
    expect(ROLE_PERMISSIONS.staff).not.toContain("members.manage");
    expect(ROLE_PERMISSIONS.manager).not.toContain("members.manage");
    expect(ROLE_PERMISSIONS.admin).toContain("members.manage");
  });

  it("gates staff/catalog/bookings by role permissions", () => {
    const staff = permissionsForRole("staff");
    const viewer = permissionsForRole("viewer");
    const manager = permissionsForRole("manager");

    expect(hasPermission(staff, "members.manage")).toBe(false);
    expect(hasPermission(staff, "business.update")).toBe(false);
    expect(hasPermission(staff, "bookings.manage")).toBe(true);
    expect(hasPermission(staff, "conversations.manage")).toBe(true);

    expect(hasPermission(viewer, "bookings.manage")).toBe(false);
    expect(hasPermission(viewer, "business.read")).toBe(true);

    expect(hasPermission(manager, "coupons.manage")).toBe(true);
    expect(hasPermission(manager, "members.manage")).toBe(false);
  });
});
