"use client";
import {useQuery,useQueryClient} from "@tanstack/react-query";
import {createContext,useCallback,useContext,useEffect,useMemo,useState} from "react";
import {apiFetch} from "./api";
import {useAuth} from "./auth-context";

export type BusinessRole="owner"|"admin"|"manager"|"staff"|"viewer";
export type Membership={businessId:string;businessName:string;role:BusinessRole;status:"active"};
type Identity={user:{sub:string;email:string;displayName:string};memberships:Membership[]};
const rolePermissions:Record<BusinessRole,string[]>={
 owner:["*"],admin:["members.manage","operations.write"],manager:["operations.write"],
 staff:["operations.assigned"],viewer:["read"]
};
type Value={businesses:Membership[];activeBusiness?:Membership;activeBusinessId?:string;
 activeMembership?:Membership;role?:BusinessRole;permissions:string[];isLoading:boolean;
 selectBusiness:(id:string)=>Promise<void>;refreshBusinesses:()=>Promise<void>};
const Context=createContext<Value|undefined>(undefined);
export const BUSINESS_STORAGE_KEY="ateno.lastBusinessId";

function readPersistedBusinessId(){
  if(typeof window==="undefined")return undefined;
  try{return localStorage.getItem(BUSINESS_STORAGE_KEY)??undefined;}
  catch{return undefined;}
}

export function chooseBusiness(memberships:Membership[],persisted?:string|null){
 if(persisted&&memberships.some(x=>x.businessId===persisted))return persisted;
 return memberships.length===1?memberships[0].businessId:undefined;
}
export function BusinessProvider({children}:{children:React.ReactNode}){
 const auth=useAuth();const queryClient=useQueryClient();
 const [activeId,setActiveId]=useState<string|undefined>(readPersistedBusinessId);
 const identity=useQuery({queryKey:["identity"],queryFn:()=>apiFetch<Identity>("/me"),
   enabled:auth.isAuthenticated&&!auth.isLoading,retry:false});
 const businesses=identity.data?.memberships??[];
 useEffect(()=>{
   if(!identity.data)return;
   setActiveId((current)=>{
     const selected=chooseBusiness(businesses,current??readPersistedBusinessId()??null);
     try{
       if(selected)localStorage.setItem(BUSINESS_STORAGE_KEY,selected);
       else localStorage.removeItem(BUSINESS_STORAGE_KEY);
     }catch{/* ignore */}
     return selected;
   });
 },[identity.data,businesses]);
 const selectBusiness=useCallback(async(id:string)=>{
   if(!businesses.some(x=>x.businessId===id))throw new Error("Business membership is no longer active.");
   await queryClient.cancelQueries({predicate:q=>q.queryKey[0]==="business"});
   setActiveId(id);
   try{localStorage.setItem(BUSINESS_STORAGE_KEY,id);}catch{/* ignore */}
   await queryClient.invalidateQueries({predicate:q=>q.queryKey[0]==="business"});
 },[businesses,queryClient]);
 const refreshBusinesses=useCallback(async()=>{await queryClient.invalidateQueries({queryKey:["identity"]})},[queryClient]);
 const activeBusiness=businesses.find(x=>x.businessId===activeId);
 // While memberships are loading, keep the shell in loading state even if we already
 // restored a persisted id — otherwise DashboardShell redirects to /select-business.
 const isLoading=auth.isLoading||(auth.isAuthenticated&&(identity.isLoading||!identity.data));
 const value=useMemo<Value>(()=>({businesses,activeBusiness,activeBusinessId:activeBusiness?.businessId,
   activeMembership:activeBusiness,role:activeBusiness?.role,
   permissions:activeBusiness?rolePermissions[activeBusiness.role]:[],isLoading,
   selectBusiness,refreshBusinesses}),[businesses,activeBusiness,isLoading,selectBusiness,refreshBusinesses]);
 return <Context.Provider value={value}>{children}</Context.Provider>;
}
export function useBusiness(){const value=useContext(Context);if(!value)throw new Error("BusinessProvider is missing");return value}
