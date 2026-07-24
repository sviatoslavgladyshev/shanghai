"use client";
import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { useAuth } from "@/lib/auth-context";
import { resolvePostAuthDestination } from "@/lib/post-auth";
export default function AuthCallback(){
 const auth=useAuth(),router=useRouter();
 useEffect(()=>{if(!auth.isLoading){if(auth.isAuthenticated)void resolvePostAuthDestination(sessionStorage.getItem("ateno.auth.returnTo")).then(destination=>{sessionStorage.removeItem("ateno.auth.returnTo");router.replace(destination)});else router.replace("/sign-in")}},[auth.isAuthenticated,auth.isLoading,router]);
 return <main className="loading">Завершаем безопасный вход…</main>
}
