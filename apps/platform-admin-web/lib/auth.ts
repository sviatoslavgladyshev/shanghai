"use client";
import { Amplify } from "aws-amplify";
import { fetchAuthSession, signInWithRedirect, signOut } from "aws-amplify/auth";
import { mockAdminFetch, mockAdminMe } from "./mock-api";
import { runtimeConfig, type RuntimeConfig } from "./runtime-config";

export type Admin = { sub: string; role: string };
export type SafeIdentity = { email?: string; sub?: string };
export type TokenClaims = {
  token_use?: string; iss?: string; client_id?: string; sub?: string; email?: string;
};
export class ApiError extends Error {
  constructor(
    message:string,
    public readonly status?:number,
    public readonly identity:SafeIdentity={},
    public readonly code?: string
  ) { super(message); }
}

let configured: Promise<RuntimeConfig> | undefined;
const postLoginRedirectKey = "platform_admin_post_login_redirect";
export function configureAuth() {
  configured ??= runtimeConfig().then(c => {
    if (c.authMode === "mock") return c;
    Amplify.configure({Auth:{Cognito:{
      userPoolId:c.cognitoUserPoolId,userPoolClientId:c.cognitoAdminClientId,
      loginWith:{oauth:{domain:new URL(c.cognitoHostedUiDomain).hostname,
        scopes:["openid","email","profile"],responseType:"code",
        redirectSignIn:[`${location.origin}/auth/callback`],
        redirectSignOut:[`${location.origin}/sign-in`]}}
    }}});
    return c;
  });
  return configured;
}

export function decodeClaims(token:string):TokenClaims {
  try {
    const payload=token.split(".")[1];
    if(!payload)return {};
    return JSON.parse(atob(payload.replace(/-/g,"+").replace(/_/g,"/"))) as TokenClaims;
  } catch { return {}; }
}

function diagnose(c:RuntimeConfig, claims:TokenClaims) {
  if(process.env.NODE_ENV==="production")return;
  const diagnostic={apiBaseUrl:`${c.apiBaseUrl}/api/v1`,userPoolId:c.cognitoUserPoolId,
    clientId:c.cognitoAdminClientId,token_use:claims.token_use,issuer:claims.iss,
    token_client_id:claims.client_id,token_sub:claims.sub};
  console.info("[platform-admin auth]",diagnostic);
  const mismatches=[
    claims.token_use!=="access"&&"token_use",
    claims.iss!==c.cognitoIssuer&&"issuer",
    claims.client_id!==c.cognitoAdminClientId&&"client_id",
    claims.sub!=="d4223c5e-1071-70a9-009e-645a9d530fef"&&"sub",
  ].filter(Boolean);
  if(mismatches.length)console.warn("[platform-admin auth] Unexpected access-token claims:",mismatches);
}

export async function accessToken(forceRefresh=false) {
  const c=await configureAuth();
  if (c.authMode === "mock") {
    return {
      c,
      token: "preview-mock-admin-token",
      claims: { token_use: "access", sub: mockAdminMe.sub } satisfies TokenClaims,
      identity: {
        email: "admin@preview.local",
        sub: mockAdminMe.sub,
      } satisfies SafeIdentity,
    };
  }
  const session=await fetchAuthSession({forceRefresh});
  const token=session.tokens?.accessToken?.toString();
  if(!token)throw new ApiError("Sign in is required.",401);
  const claims=decodeClaims(token);
  diagnose(c,claims);
  return {c,token,claims,identity:{
    email:session.tokens?.idToken?.payload.email as string|undefined,
    sub:claims.sub
  } satisfies SafeIdentity};
}

async function request<T>(path:string,init:RequestInit|undefined,forceRefresh:boolean) {
  const {c,token,identity}=await accessToken(forceRefresh);
  if (c.authMode === "mock") {
    if (c.environment !== "dev_preview") {
      throw new ApiError("Mock API is only available in dev_preview", 500, identity);
    }
    return { data: mockAdminFetch<T>(path, init), identity, status: 200 };
  }
  const response=await fetch(`${c.apiBaseUrl}/api/v1${path}`,{
    ...init,cache:"no-store",
    headers:{"content-type":"application/json",authorization:`Bearer ${token}`,...init?.headers}
  });
  if(process.env.NODE_ENV!=="production")
    console.info("[platform-admin api]",{path,status:response.status});
  let body:unknown;
  try { body=await response.json(); } catch { body=undefined; }
  if(!response.ok) {
    const errorPayload = (body as {error?:{code?:string;message?:string}})?.error;
    const message = errorPayload?.message ?? `Request failed (${response.status}).`;
    throw new ApiError(message, response.status, identity, errorPayload?.code);
  }
  return {data:(body as {data:T}).data,identity,status:response.status};
}

export async function adminRequest<T>(path:string,init?:RequestInit) {
  const c = await configureAuth();
  if (c.authMode === "mock") {
    return request<T>(path, init, false);
  }
  try { return await request<T>(path,init,false); }
  catch(error) {
    if(error instanceof ApiError&&(error.status===401||error.status===403))
      return request<T>(path,init,true);
    throw error;
  }
}
export async function adminFetch<T>(path:string,init?:RequestInit):Promise<T>{
  return (await adminRequest<T>(path,init)).data;
}
export function consumePostLoginRedirect(defaultPath="/"){
  if(typeof window==="undefined")return defaultPath;
  const value=sessionStorage.getItem(postLoginRedirectKey);
  if(value)sessionStorage.removeItem(postLoginRedirectKey);
  return value&&value.startsWith("/")?value:defaultPath;
}

export async function login(nextPath?:string){
  const c = await configureAuth();
  if (c.authMode === "mock") {
    if (typeof window !== "undefined") {
      location.assign(nextPath && nextPath.startsWith("/") ? nextPath : "/");
    }
    return;
  }
  if(typeof window!=="undefined"&&nextPath&&nextPath.startsWith("/")){
    sessionStorage.setItem(postLoginRedirectKey,nextPath);
  }
  await clearLocalAuthState();
  await configureAuth();
  await signInWithRedirect();
}
export async function logout(){
  const c = await configureAuth();
  if (c.authMode === "mock") {
    clearBrowserAuthStorage();
    return;
  }
  await configureAuth();
  try { await signOut(); } finally { clearBrowserAuthStorage(); }
}
export function clearBrowserAuthStorage(){
  if(typeof window==="undefined")return;
  for(const storage of [localStorage,sessionStorage]){
    for(let index=storage.length-1;index>=0;index--){
      const key=storage.key(index);
      if(key&&/(cognito|amplify|oauth|oidc)/i.test(key))storage.removeItem(key);
    }
  }
}
export async function clearLocalAuthState(){ clearBrowserAuthStorage(); }
