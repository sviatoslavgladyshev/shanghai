"use client";
import { useEffect,useState } from "react";
import { accessToken,consumePostLoginRedirect } from "@/lib/auth";
export default function Callback(){
 const[error,setError]=useState("");
 useEffect(()=>{accessToken(true).then(()=>location.replace(consumePostLoginRedirect("/"))).catch(e=>setError(e instanceof Error?e.message:String(e)))},[]);
 return <main className="content">{error?<div className="error">{error}</div>:"Completing secure sign-in and refreshing the session…"}</main>
}
