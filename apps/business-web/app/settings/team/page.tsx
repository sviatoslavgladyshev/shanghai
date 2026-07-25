"use client";
import {FormEvent,useState} from "react";import {useQuery,useMutation,useQueryClient} from "@tanstack/react-query";
import {DashboardShell} from "@/components/dashboard-shell";import {PortalApiError,apiFetch} from "@/lib/api";import {useBusiness} from "@/lib/business-context";
type Member={userSub:string;email:string;displayName:string;role:string;status:string;createdAt:string};
type Invitation={id:string;email:string;role:string;status:string;deliveryStatus?:string;deliveryErrorCode?:string|null;providerMessageId?:string|null;invitedBy:string;createdAt:string;expiresAt:string;acceptedAt?:string;revokedAt?:string};
export default function Team(){const {activeBusinessId,activeBusiness,role}=useBusiness();const qc=useQueryClient();const [message,setMessage]=useState("");
 const canManage=role==="owner"||role==="admin";
 const members=useQuery({queryKey:["business",activeBusinessId,"members"],queryFn:()=>apiFetch<Member[]>(`/businesses/${activeBusinessId}/members`),enabled:!!activeBusinessId});
 const invitations=useQuery({queryKey:["business",activeBusinessId,"invitations"],queryFn:()=>apiFetch<Invitation[]>(`/businesses/${activeBusinessId}/invitations`),enabled:!!activeBusinessId&&canManage});
 const refresh=()=>Promise.all([qc.invalidateQueries({queryKey:["business",activeBusinessId,"members"]}),qc.invalidateQueries({queryKey:["business",activeBusinessId,"invitations"]})]);
 const invite=useMutation({mutationFn:(body:{email:string;role:string;personalMessage:string})=>apiFetch(`/businesses/${activeBusinessId}/invitations`,{method:"POST",body:JSON.stringify(body)}),onSuccess:async()=>{setMessage("Приглашение отправлено");await refresh()},onError:e=>setMessage(invitationErrorMessage(e))});
 const invitationAction=useMutation({mutationFn:({id,action}:{id:string;action:"resend"|"revoke"})=>apiFetch(`/businesses/${activeBusinessId}/invitations/${id}/${action}`,{method:"POST",body:JSON.stringify({reason:action==="revoke"?"Revoked by business administrator":"Resent by business administrator"})}),onSuccess:refresh,onError:e=>setMessage(invitationErrorMessage(e))});
 const memberAction=useMutation({mutationFn:({member,body,remove}:{member:Member;body?:object;remove?:boolean})=>apiFetch(`/businesses/${activeBusinessId}/members/${member.userSub}`,{method:remove?"DELETE":"PATCH",body:JSON.stringify(body)}),onSuccess:refresh,onError:e=>setMessage(e.message)});
 function submit(e:FormEvent<HTMLFormElement>){e.preventDefault();const f=new FormData(e.currentTarget);invite.mutate({email:String(f.get("email")).trim().toLowerCase(),role:String(f.get("role")),personalMessage:String(f.get("personalMessage")??"")})}
 const grantable=role==="owner"?["admin","manager","staff","viewer"]:["manager","staff","viewer"];
 return <DashboardShell><div className="page-heading"><div><span>{activeBusiness?.businessName}</span><h1>Команда и приглашения</h1></div></div>
 {canManage&&<section className="panel"><h2>Пригласить сотрудника</h2><form className="settings-form" onSubmit={submit}><label>Email<input className="input" name="email" type="email" required/></label><label>Роль<select className="input" name="role">{grantable.map(item=><option key={item}>{item}</option>)}</select></label><label>Личное сообщение<textarea className="input" name="personalMessage" rows={3}/></label><button className="button" disabled={invite.isPending}>Отправить приглашение</button></form>{message&&<p>{message}</p>}</section>}
 <section className="panel"><h2>Участники</h2>{members.isLoading?<p>Загрузка…</p>:<div className="data-grid">{(members.data??[]).map(m=><article className="data-card" key={m.userSub}><h3>{m.displayName||m.email}</h3><p>{m.email}</p><small>{m.status} · с {new Date(m.createdAt).toLocaleDateString()}</small><div>{canManage&&m.role!=="owner"?<select value={m.role} onChange={e=>memberAction.mutate({member:m,body:{role:e.target.value,reason:"Role changed in team settings"}})}>{grantable.map(x=><option key={x}>{x}</option>)}</select>:<b>{m.role}</b>} {canManage&&m.role!=="owner"&&<><button onClick={()=>memberAction.mutate({member:m,body:{status:m.status==="active"?"inactive":"active",reason:"Membership status changed in team settings"}})}>{m.status==="active"?"Деактивировать":"Активировать"}</button><button onClick={()=>confirm("Удалить участника?")&&memberAction.mutate({member:m,remove:true,body:{reason:"Removed in team settings"}})}>Удалить</button></>}</div></article>)}</div>}</section>
 {canManage&&<section className="panel"><h2>История приглашений</h2><div className="data-grid">{(invitations.data??[]).map(i=><article className="data-card" key={i.id}><h3>{i.email}</h3><p>{i.role} · {i.status}</p><small>Доставка: {deliverySummary(i)}<br/>Пригласил: {i.invitedBy}<br/>Создано: {new Date(i.createdAt).toLocaleString()}<br/>Истекает: {new Date(i.expiresAt).toLocaleString()}</small>{i.status==="pending"&&<div><button onClick={()=>invitationAction.mutate({id:i.id,action:"resend"})}>Повторить</button><button onClick={()=>invitationAction.mutate({id:i.id,action:"revoke"})}>Отозвать</button></div>}</article>)}</div></section>}
 </DashboardShell>}

function invitationErrorMessage(error: unknown): string {
 if (error instanceof PortalApiError && error.code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED") {
  return "Amazon SES is still in sandbox mode. This recipient must be verified in SES before an invitation email can be delivered.";
 }
 return error instanceof Error ? error.message : String(error);
}

function deliverySummary(invitation: Invitation): string {
 if (!invitation.deliveryStatus || invitation.deliveryStatus === "pending") return "pending";
 if (invitation.deliveryStatus === "failed") {
  return invitation.deliveryErrorCode ? `failed (${invitation.deliveryErrorCode})` : "failed";
 }
 if (invitation.deliveryStatus === "sent" && invitation.providerMessageId) {
  return `sent (${invitation.providerMessageId})`;
 }
 return invitation.deliveryStatus;
}
