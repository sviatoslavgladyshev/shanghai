import {describe,expect,it} from "vitest";
import {chooseBusiness,type Membership} from "./business-context";
const membership=(id:string):Membership=>({businessId:id,businessName:id,role:"owner",status:"active"});
describe("business selection",()=>{
 it("returns no selection for zero memberships",()=>expect(chooseBusiness([],null)).toBeUndefined());
 it("automatically selects one membership",()=>expect(chooseBusiness([membership("one")],null)).toBe("one"));
 it("requires a choice for multiple memberships",()=>expect(chooseBusiness([membership("one"),membership("two")],null)).toBeUndefined());
 it("restores only a valid persisted membership",()=>{
  expect(chooseBusiness([membership("one"),membership("two")],"two")).toBe("two");
  expect(chooseBusiness([membership("one"),membership("two")],"removed")).toBeUndefined();
 });
});
