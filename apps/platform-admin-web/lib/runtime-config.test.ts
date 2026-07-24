import {describe,expect,it} from "vitest";import {validateRuntimeConfig} from "./runtime-config";
const valid={apiBaseUrl:"https://api.example",cognitoUserPoolId:"ap-east-1_pool",
 cognitoHostedUiDomain:"https://ateno.auth.ap-east-1.amazoncognito.com",
 cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_pool",
 cognitoAdminClientId:"admin-client"};
describe("isolated admin runtime configuration",()=>{
 it("requires the dedicated admin client",()=>expect(validateRuntimeConfig(valid).cognitoAdminClientId).toBe("admin-client"));
 it("rejects business client configuration",()=>expect(()=>validateRuntimeConfig({...valid,cognitoWebClientId:"business"})).toThrow());
});
