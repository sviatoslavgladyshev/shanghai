"use client";
import {useEffect,useState} from "react";import {AdminShell} from "@/components/admin-shell";import {adminFetch} from "@/lib/auth";
export default function Audit(){const [rows,setRows]=useState<Record<string,unknown>[]>([]);useEffect(()=>{adminFetch<Record<string,unknown>[]>("/platform-admin/audit").then(setRows)},[]);
return <AdminShell><h1>Administrative audit</h1><div className="stack">{rows.map((r,i)=><div className="card" key={String(r.id??i)}><b>{String(r.action)}</b><p>{String(r.reason??"No reason")}</p><small className="muted">{String(r.createdAt)}</small></div>)}</div></AdminShell>}
