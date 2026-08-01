import {describe,expect,it} from "vitest";
import {platformAdminPermissions} from "./permissions.js";
describe("platform administrator permissions",()=>{
 it("allows reviewers to write verification but not platform admin management",()=>{
  expect([...platformAdminPermissions.reviewer].sort()).toEqual(
    ["business.verification.write", "read"].sort(),
  );
 });
 it("limits support and reserves business suspension for super admin",()=>{
  expect(platformAdminPermissions.support.has("membership.write")).toBe(true);
  expect(platformAdminPermissions.support.has("business.status")).toBe(false);
  expect(platformAdminPermissions.super_admin.has("business.status")).toBe(true);
 });
 it("reserves platform-admin invitation and role management for super admin",()=>{
  expect(platformAdminPermissions.super_admin.has("platform_admin.manage")).toBe(true);
  expect(platformAdminPermissions.support.has("platform_admin.manage")).toBe(false);
  expect(platformAdminPermissions.reviewer.has("platform_admin.manage")).toBe(false);
 });
});
