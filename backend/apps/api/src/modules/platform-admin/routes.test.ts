import {describe,expect,it} from "vitest";
import {platformAdminPermissions} from "./permissions.js";
describe("platform administrator permissions",()=>{
 it("does not grant reviewer mutation access",()=>{
  expect([...platformAdminPermissions.reviewer]).toEqual(["read"]);
 });
 it("limits support and reserves business suspension for super admin",()=>{
  expect(platformAdminPermissions.support.has("membership.write")).toBe(true);
  expect(platformAdminPermissions.support.has("business.status")).toBe(false);
  expect(platformAdminPermissions.super_admin.has("business.status")).toBe(true);
 });
});
