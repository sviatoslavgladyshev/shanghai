import { describe, expect, it } from "vitest";
import {
  canManageMembers,
  canWriteOps,
  grantableRoles,
} from "./permissions";

describe("canWriteOps", () => {
  it("allows wildcard and operations.write permissions", () => {
    expect(canWriteOps(["*"])).toBe(true);
    expect(canWriteOps(["operations.write"])).toBe(true);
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
