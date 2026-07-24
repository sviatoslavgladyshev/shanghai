import {describe,expect,it} from "vitest";
import {workspaceDestination} from "./post-auth";
describe("post-auth workspace routing",()=>{
 it("sends a new account directly to onboarding",()=>expect(workspaceDestination(0)).toBe("/onboarding/business"));
 it("opens the only business",()=>expect(workspaceDestination(1)).toBe("/overview"));
 it("requires selection for multiple businesses",()=>expect(workspaceDestination(2)).toBe("/select-business"));
});
