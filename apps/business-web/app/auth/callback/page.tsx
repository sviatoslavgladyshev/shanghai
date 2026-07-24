"use client";
import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { useAuth } from "@/lib/auth-context";
import { safeReturnTo } from "@/lib/auth-utils";
export default function AuthCallback(){
 const auth=useAuth(),router=useRouter();
 useEffect(()=>{if(!auth.isLoading){if(auth.isAuthenticated)router.replace(safeReturnTo(sessionStorage.getItem("ateno.auth.returnTo")));else router.replace("/sign-in")}},[auth.isAuthenticated,auth.isLoading,router]);
 return <main className="loading">Завершаем безопасный вход…</main>
}
