import {beforeEach,describe,expect,it,vi} from "vitest";

const fetchAuthSession=vi.fn();
const signOut=vi.fn();
vi.mock("aws-amplify",()=>({Amplify:{configure:vi.fn()}}));
vi.mock("aws-amplify/auth",()=>({
 fetchAuthSession,signOut,signInWithRedirect:vi.fn()
}));
vi.mock("./runtime-config",()=>({
 runtimeConfig:vi.fn(async()=>({
  apiBaseUrl:"https://d25ignn68vj6do.cloudfront.net",
  cognitoUserPoolId:"ap-east-1_8ucf69Kkb",
  cognitoHostedUiDomain:"https://ateno.auth.ap-east-1.amazoncognito.com",
  cognitoIssuer:"https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_8ucf69Kkb",
  cognitoAdminClientId:"3o7q2v01pnglb7p3jpsnb6adih"
 }))
}));

const accessToken={toString:()=> "ACCESS_TOKEN",payload:{}};
const idToken={toString:()=> "ID_TOKEN",payload:{email:"glsvyatoslav@gmail.com"}};
function response(status:number,data:unknown){
 return {ok:status>=200&&status<300,status,json:async()=>data} as Response;
}

describe("platform admin API authentication",()=>{
 beforeEach(()=>{
  vi.clearAllMocks();
  vi.stubGlobal("location",{origin:"https://admin.example"});
  fetchAuthSession.mockResolvedValue({tokens:{accessToken,idToken}});
 });
 it("uses the access token and grants a valid admin",async()=>{
  const fetch=vi.fn(async(_input:RequestInfo|URL,_init?:RequestInit)=>response(200,{data:{sub:"sub",role:"super_admin"}}));
  vi.stubGlobal("fetch",fetch);
  const {adminRequest}=await import("./auth");
  expect((await adminRequest<{role:string}>("/platform-admin/me")).data.role).toBe("super_admin");
  expect(fetch.mock.calls[0][1]?.headers).toMatchObject({authorization:"Bearer ACCESS_TOKEN"});
  expect(JSON.stringify(fetch.mock.calls[0])).not.toContain("ID_TOKEN");
 });
 it("refreshes a stale token and retries once",async()=>{
  vi.stubGlobal("fetch",vi.fn()
   .mockResolvedValueOnce(response(401,{error:{message:"expired"}}))
   .mockResolvedValueOnce(response(200,{data:{role:"super_admin"}})));
  const {adminRequest}=await import("./auth");
  await adminRequest("/platform-admin/me");
  expect(fetchAuthSession).toHaveBeenNthCalledWith(2,{forceRefresh:true});
 });
 it("surfaces 401 after a failed refresh",async()=>{
  vi.stubGlobal("fetch",vi.fn(async()=>response(401,{error:{message:"unauthorized"}})));
  const {adminRequest,ApiError}=await import("./auth");
  await expect(adminRequest("/platform-admin/me")).rejects.toMatchObject({status:401});
  expect(ApiError).toBeDefined();
  expect(fetchAuthSession).toHaveBeenCalledTimes(2);
 });
 it("confirms a genuine 403 with a fresh token",async()=>{
  vi.stubGlobal("fetch",vi.fn(async()=>response(403,{error:{message:"forbidden"}})));
  const {adminRequest}=await import("./auth");
  await expect(adminRequest("/platform-admin/me")).rejects.toMatchObject({status:403});
  expect(fetchAuthSession).toHaveBeenNthCalledWith(2,{forceRefresh:true});
 });
 it("does not mislabel an unavailable API as forbidden",async()=>{
  vi.stubGlobal("fetch",vi.fn(async()=>{throw new TypeError("offline")}));
  const {adminRequest,ApiError}=await import("./auth");
  await expect(adminRequest("/platform-admin/me")).rejects.not.toBeInstanceOf(ApiError);
 });
 it("always obtains the current user's session instead of caching a token",async()=>{
  vi.stubGlobal("fetch",vi.fn(async()=>response(200,{data:{role:"super_admin"}})));
  const {adminRequest}=await import("./auth");
  await adminRequest("/platform-admin/me");await adminRequest("/platform-admin/me");
  expect(fetchAuthSession).toHaveBeenCalledTimes(2);
 });
});
