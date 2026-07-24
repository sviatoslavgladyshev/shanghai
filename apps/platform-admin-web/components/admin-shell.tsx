"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { adminFetch,logout } from "@/lib/auth";
export function AdminShell({children}:{children:React.ReactNode}){
  const [state,setState]=useState<"loading"|"allowed"|"denied">("loading");
  useEffect(()=>{adminFetch("/platform-admin/me").then(()=>setState("allowed")).catch(()=>setState("denied"))},[]);
  if(state==="loading")return <main className="content">Checking administrator access…</main>;
  if(state==="denied")return <main className="content"><div className="card stack"><h1>Access denied</h1><p>An active server-side platform administrator record is required.</p><Link href="/sign-in">Return to sign in</Link></div></main>;
  return <div className="shell"><aside className="nav"><div className="brand">Ateno Admin</div>
    <Link href="/">Overview</Link><Link href="/users">Flutter clients</Link><Link href="/businesses">Businesses</Link>
    <Link href="/business-team">Business teams</Link><Link href="/invitations">Invitations</Link>
    <Link href="/audit">Audit</Link><Link href="/support">Support</Link><Link href="/settings">Settings</Link>
    <button className="button secondary" onClick={()=>void logout()}>Sign out</button>
  </aside><main className="content">{children}</main></div>
}
