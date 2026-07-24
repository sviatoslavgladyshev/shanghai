"use client";
import { useEffect } from "react";
import { configureAuth } from "@/lib/auth";
export default function Callback(){useEffect(()=>{configureAuth().then(()=>location.replace("/"))},[]);return <main className="content">Completing secure sign-in…</main>}
