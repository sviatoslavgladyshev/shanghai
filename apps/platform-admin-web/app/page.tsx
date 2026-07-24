"use client";
import { useEffect,useState } from "react";
import { AdminShell } from "@/components/admin-shell";
import { adminFetch } from "@/lib/auth";
type Overview={users:number;businesses:number;memberships:number;pendingInvitations:number};
export default function Overview(){const [data,setData]=useState<Overview>();
 useEffect(()=>{adminFetch<Overview>("/platform-admin/overview").then(setData).catch(()=>{})},[]);
 return <AdminShell><div className="top"><div><p className="muted">PLATFORM</p><h1>Overview</h1></div></div>
 <div className="grid">{Object.entries(data??{}).map(([label,value])=><div className="card" key={label}><div className="muted">{label}</div><div className="metric">{value}</div></div>)}</div></AdminShell>}
