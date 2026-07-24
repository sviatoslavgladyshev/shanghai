"use client";
import { Amplify } from "aws-amplify";
import { fetchAuthSession, signInWithRedirect, signOut } from "aws-amplify/auth";
import { runtimeConfig } from "./runtime-config";
let configured = false;
export async function configureAuth() {
  if(configured) return runtimeConfig();
  const c=await runtimeConfig();
  Amplify.configure({Auth:{Cognito:{
    userPoolId:c.cognitoUserPoolId,userPoolClientId:c.cognitoAdminClientId,
    loginWith:{oauth:{domain:new URL(c.cognitoHostedUiDomain).hostname,
      scopes:["openid","email","profile"],responseType:"code",
      redirectSignIn:[`${location.origin}/auth/callback`],
      redirectSignOut:[`${location.origin}/sign-in`]}}
  }}});
  configured=true;
  return c;
}
export async function login(){await configureAuth();await signInWithRedirect();}
export async function logout(){await configureAuth();await signOut();}
export async function adminFetch<T>(path:string,init?:RequestInit):Promise<T>{
  const c=await configureAuth();
  const token=(await fetchAuthSession()).tokens?.accessToken?.toString();
  if(!token) throw new Error("Sign in is required.");
  const response=await fetch(`${c.apiBaseUrl}/api/v1${path}`,{
    ...init,headers:{"content-type":"application/json",authorization:`Bearer ${token}`,...init?.headers}
  });
  const body=await response.json();
  if(!response.ok) throw new Error(body?.error?.message??"Request failed.");
  return body.data as T;
}
