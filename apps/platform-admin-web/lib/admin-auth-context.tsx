"use client";
import {createContext,useCallback,useContext,useEffect,useMemo,useState} from "react";
import {Admin,adminRequest,ApiError,logout,SafeIdentity} from "./auth";

export type AuthState="authenticating"|"checking-admin-access"|"authenticated-admin"|
  "unauthenticated"|"forbidden"|"network-error";
type Context={state:AuthState;admin?:Admin;identity:SafeIdentity;responseStatus?:number;
  retry:()=>Promise<void>;signOut:()=>Promise<void>};
const AdminAuthContext=createContext<Context|undefined>(undefined);

export function AdminAuthProvider({children}:{children:React.ReactNode}){
  const [state,setState]=useState<AuthState>("authenticating");
  const [admin,setAdmin]=useState<Admin>();
  const [identity,setIdentity]=useState<SafeIdentity>({});
  const [responseStatus,setResponseStatus]=useState<number>();
  const check=useCallback(async()=>{
    setAdmin(undefined);setResponseStatus(undefined);setState("checking-admin-access");
    try{
      const result=await adminRequest<Admin>("/platform-admin/me");
      setAdmin(result.data);setIdentity(result.identity);setResponseStatus(result.status);
      setState("authenticated-admin");
    }catch(error){
      const status=error instanceof ApiError?error.status:undefined;
      if(error instanceof ApiError)setIdentity(error.identity);
      setResponseStatus(status);
      if(status===401){
        setState("unauthenticated");
        await logout().catch(()=>undefined);
      }else if(status===403)setState("forbidden");
      else setState("network-error");
    }
  },[]);
  useEffect(()=>{void check()},[check]);
  const signOut=useCallback(async()=>{
    setAdmin(undefined);setIdentity({});setResponseStatus(undefined);setState("unauthenticated");
    await logout();location.assign("/sign-in");
  },[]);
  const value=useMemo(()=>({state,admin,identity,responseStatus,retry:check,signOut}),
    [state,admin,identity,responseStatus,check,signOut]);
  return <AdminAuthContext.Provider value={value}>{children}</AdminAuthContext.Provider>;
}
export function useAdminAuth(){
  const value=useContext(AdminAuthContext);
  if(!value)throw new Error("useAdminAuth must be used inside AdminAuthProvider");
  return value;
}
