import {describe,expect,it} from "vitest";import {validateRuntimeConfig} from "./runtime-config";
const valid={apiBaseUrl:"https://d25ignn68vj6do.cloudfront.net",cognitoUserPoolId:"ap-east-1_8ucf69Kkb",
 cognitoHostedUiDomain:"https://ateno.auth.ap-east-1.amazoncognito.com",
 cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_8ucf69Kkb",
 cognitoAdminClientId:"3o7q2v01pnglb7p3jpsnb6adih"};
describe("isolated admin runtime configuration",()=>{
 it("requires the dedicated admin client",()=>expect(validateRuntimeConfig(valid).cognitoAdminClientId).toBe("3o7q2v01pnglb7p3jpsnb6adih"));
 it("rejects business client configuration",()=>expect(()=>validateRuntimeConfig({...valid,cognitoWebClientId:"business"})).toThrow());
 it("rejects alternate pools, clients, and APIs",()=>{
  expect(()=>validateRuntimeConfig({...valid,apiBaseUrl:"http://localhost:3000"})).toThrow();
  expect(()=>validateRuntimeConfig({...valid,cognitoAdminClientId:"old-client"})).toThrow();
 });
});
