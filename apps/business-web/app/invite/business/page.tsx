"use client";
import Link from "next/link";import {useEffect,useState} from "react";import {useRouter,useSearchParams} from "next/navigation";
import {apiFetch} from "@/lib/api";import {rememberReturnTo,useAuth} from "@/lib/auth-context";import {useBusiness} from "@/lib/business-context";
const key="ateno.pendingBusinessInvitation";
type Preview={businessName:string;role:string;inviterName:string;expiresAt:string;status:string};
export default function Invitation(){const params=useSearchParams();const auth=useAuth();const business=useBusiness();const router=useRouter();
 const [token,setToken]=useState("");const [preview,setPreview]=useState<Preview>();const [error,setError]=useState("");const [accepting,setAccepting]=useState(false);
 useEffect(()=>{const incoming=params.get("token");const value=incoming??sessionStorage.getItem(key)??"";if(incoming){sessionStorage.setItem(key,incoming);history.replaceState(null,"","/invite/business/")}setToken(value);
  if(value)apiFetch<Preview>(`/business-invitations/preview?token=${encodeURIComponent(value)}`).then(setPreview).catch(e=>{sessionStorage.removeItem(key);setError(e.message)});
 },[params]);
 async function accept(){setAccepting(true);try{const result=await apiFetch<{businessId:string}>("/business-invitations/accept",{method:"POST",body:JSON.stringify({token})});sessionStorage.removeItem(key);localStorage.setItem("ateno.lastBusinessId",result.businessId);await business.refreshBusinesses();router.replace("/overview")}catch(e){setError(e instanceof Error?e.message:String(e));setAccepting(false)}}
 return <main className="auth-page"><section className="auth-card"><span className="eyebrow">ПРИГЛАШЕНИЕ</span><h1>{preview?.businessName??"Приглашение в команду"}</h1>{error&&<p className="auth-alert error">{error}</p>}{preview&&<><p>Вас приглашает {preview.inviterName} с ролью <b>{preview.role}</b>. Действительно до {new Date(preview.expiresAt).toLocaleString()}.</p>{auth.isAuthenticated?<button className="auth-button" disabled={accepting||preview.status!=="pending"} onClick={()=>void accept()}>{accepting?"Добавляем…":"Принять приглашение"}</button>:<div className="auth-form"><Link className="auth-button" href="/sign-in?returnTo=/invite/business">Войти</Link><Link className="auth-button secondary" href="/sign-up" onClick={()=>rememberReturnTo("/invite/business")}>Создать аккаунт</Link></div>}</>}</section></main>}
