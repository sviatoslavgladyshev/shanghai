import {describe,expect,it} from "vitest";
import {rolePermissions} from "./permissions.js";
describe("business role permission matrix",()=>{
 it("keeps owner-only operations owner-only",()=>{
  expect(rolePermissions.owner.has("ownership.transfer")).toBe(true);
  expect(rolePermissions.admin.has("ownership.transfer")).toBe(false);
  expect(rolePermissions.manager.has("business.delete")).toBe(false);
 });
 it("keeps viewers read-only",()=>{
  expect([...rolePermissions.viewer]).toEqual(["business.read"]);
 });
 it("allows managers operations without member management",()=>{
  expect(rolePermissions.manager.has("bookings.manage")).toBe(true);
  expect(rolePermissions.manager.has("members.manage")).toBe(false);
 });
});
