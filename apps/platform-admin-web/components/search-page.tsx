"use client";
import { useEffect,useState } from "react";
import { AdminShell } from "./admin-shell";
import { adminFetch } from "@/lib/auth";
export function SearchPage({kind}:{kind:"users"|"businesses"}){
 const [query,setQuery]=useState("");const [rows,setRows]=useState<Record<string,unknown>[]>([]);const [error,setError]=useState("");
 const load=()=>adminFetch<Record<string,unknown>[]>(`/platform-admin/${kind}?query=${encodeURIComponent(query)}`).then(setRows).catch(e=>setError(String(e.message)));
 const changeClientStatus=async(row:Record<string,unknown>)=>{const sub=String(row.sub);const status=row.status==="ACTIVE"?"SUSPENDED":"ACTIVE";
  const confirmation=prompt(`Type the Cognito sub to confirm ${status}: ${sub}`);if(confirmation!==sub)return;
  const reason=prompt("Required audit reason");if(!reason)return;
  try{await adminFetch(`/platform-admin/users/${sub}/status`,{method:"PATCH",body:JSON.stringify({status,confirmation,reason})});await load()}catch(e){setError(e instanceof Error?e.message:String(e))}};
 useEffect(()=>{load()},[]);
 return <AdminShell><div className="top"><h1>{kind==="users"?"Users":"Businesses"}</h1></div>
 <div className="row" style={{marginBottom:18}}><input className="input" value={query} onChange={e=>setQuery(e.target.value)} placeholder="Email, name or UUID"/><button className="button" onClick={load}>Search</button></div>{kind==="users"&&<p className="muted">These are Flutter/customer identities. Status changes require super-admin authorization, typed confirmation and an audit reason.</p>}
 {error&&<p className="error">{error}</p>}<div className="card" style={{overflowX:"auto"}}><table><tbody>{rows.map((row,index)=><tr key={String(row.id??row.sub??index)}>{Object.entries(row).filter(([,v])=>typeof v!=="object").map(([k,v])=><td key={k}><small className="muted">{k}</small><br/>{String(v??"—")}</td>)}{kind==="users"&&<td><button className="button secondary" onClick={()=>void changeClientStatus(row)}>{row.status==="ACTIVE"?"Suspend":"Reactivate"}</button></td>}</tr>)}</tbody></table></div></AdminShell>
}
