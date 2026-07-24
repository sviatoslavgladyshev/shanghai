"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import { useParams } from "next/navigation";
import { useAuth } from "@/lib/auth-context";
import { DashboardShell } from "@/components/dashboard-shell";
import {
  apiFetch, Booking, Conversation, Coupon, Message, Notification,
} from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { useEffect, useMemo, useState } from "react";
import { subscribeToWebPush } from "@/lib/web-push";

const titles: Record<string, string> = {
  overview: "Обзор", calendar: "Календарь", bookings: "Бронирования",
  messages: "Сообщения", services: "Услуги", staff: "Сотрудники",
  availability: "Доступность", coupons: "Купоны", customers: "Клиенты",
  notifications: "Уведомления", analytics: "Аналитика", locations: "Локации",
  settings: "Настройки",
};

function Empty({ text }: { text: string }) {
  return <div className="empty">{text}</div>;
}

export default function DashboardSection() {
  const section = String(useParams().section);
  const auth = useAuth();
  const authenticated = auth.isAuthenticated && !auth.isLoading;
  return (
    <DashboardShell>
      <div className="page-heading"><div><span>Ateno China</span><h1>{titles[section] ?? section}</h1></div></div>
      {section === "overview" && <Overview enabled={authenticated}/>}
      {(section === "bookings" || section === "calendar") && <Bookings enabled={authenticated} calendar={section === "calendar"}/>}
      {section === "messages" && <Messages enabled={authenticated}/>}
      {section === "coupons" && <Coupons enabled={authenticated}/>}
      {section === "notifications" && <Notifications enabled={authenticated}/>}
      {["services","staff","locations","customers","availability","analytics"].includes(section) && <OperationalSection section={section} enabled={authenticated}/>}
      {section==="settings"&&<BusinessSettings enabled={authenticated}/>}
    </DashboardShell>
  );
}

function OperationalSection({section,enabled}:{section:string;enabled:boolean}){
 const id=useBusiness().activeBusinessId;
 const endpoint=section==="customers"?`/businesses/${id}/customers`:
   section==="analytics"?`/businesses/${id}/analytics`:
   section==="availability"?`/businesses/${id}/locations`:`/businesses/${id}/${section}`;
 const query=useQuery({queryKey:["business",id,section],queryFn:()=>apiFetch<Record<string,unknown>[]|Record<string,unknown>>(endpoint),enabled:enabled&&!!id});
 if(query.isLoading)return <section className="panel"><Empty text="Загрузка данных…"/></section>;
 if(query.error)return <section className="panel"><p className="auth-alert error">{query.error.message}</p></section>;
 if(section==="analytics"){const value=(query.data??{}) as Record<string,unknown>;return <div className="metrics">{Object.entries(value).map(([key,v])=><article key={key}><span>{key}</span><strong>{String(v??0)}</strong></article>)}</div>}
 const rows=Array.isArray(query.data)?query.data:[];
 return <section className="panel"><h2>{titles[section]}</h2>{rows.length===0?<Empty text="Данных пока нет. Добавьте их в настройках бизнеса или после первых бронирований."/>:
 <div className="data-grid">{rows.map((row,index)=><article className="data-card" key={String(row.id??row.customerSub??index)}>{Object.entries(row).filter(([,v])=>typeof v!=="object").map(([key,value])=><div key={key}><small>{key}</small><b>{String(value??"—")}</b></div>)}</article>)}</div>}</section>
}

function BusinessSettings({enabled}:{enabled:boolean}){
 const business=useBusiness();const id=business.activeBusinessId;const qc=useQueryClient();const [message,setMessage]=useState("");
 const profile=useQuery({queryKey:["identity"],queryFn:()=>apiFetch<{user:{sub:string;email:string;displayName:string};memberships:unknown[]}>("/me"),enabled});
 const details=useQuery({queryKey:["business",id,"profile"],queryFn:()=>apiFetch<Record<string,unknown>>(`/businesses/${id}`),enabled:enabled&&!!id});
 const save=useMutation({mutationFn:(body:Record<string,string>)=>apiFetch(`/businesses/${id}`,{method:"PATCH",body:JSON.stringify(body)}),onSuccess:async()=>{setMessage("Настройки сохранены");await Promise.all([qc.invalidateQueries({queryKey:["business",id,"profile"]}),business.refreshBusinesses()])},onError:e=>setMessage(e.message)});
 const data=details.data;
 return <div className="settings-grid"><section className="panel"><h2>Профиль пользователя</h2><dl className="profile-list"><div><dt>Имя</dt><dd>{profile.data?.user.displayName||"—"}</dd></div><div><dt>Email</dt><dd>{profile.data?.user.email||"—"}</dd></div><div><dt>Cognito sub</dt><dd><code>{profile.data?.user.sub}</code></dd></div><div><dt>Роль</dt><dd>{business.role}</dd></div></dl><a className="button" href="/settings/team">Команда и доступ</a></section>
 <section className="panel"><h2>Настройки бизнеса</h2>{data&&<form className="settings-form" onSubmit={event=>{event.preventDefault();save.mutate(Object.fromEntries(new FormData(event.currentTarget)) as Record<string,string>)}}>
 {([["name","Название"],["category","Категория"],["countryRegion","Страна / регион"],["city","Город"],["address","Адрес"],["contactEmail","Email"],["phone","Телефон"],["timezone","Часовой пояс"]] as const).map(([name,label])=><label key={name}>{label}<input name={name} className="input" defaultValue={String(data[name]??"")}/></label>)}
 <label>Описание<textarea name="description" className="input" rows={4} defaultValue={String(data.description??"")}/></label>{message&&<p>{message}</p>}<button className="button" disabled={save.isPending}>Сохранить</button></form>}</section></div>
}

function Overview({ enabled }: { enabled: boolean }) {
  const id = useBusiness().activeBusinessId;
  const bookings = useQuery({ queryKey:["business",id,"bookings"], queryFn:()=>apiFetch<Booking[]>(`/business/bookings?businessId=${id}`), enabled:enabled&&!!id });
  const conversations = useQuery({ queryKey:["business",id,"conversations"], queryFn:()=>apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`), enabled:enabled&&!!id });
  const notifications = useQuery({ queryKey:["business",id,"notification-count"], queryFn:()=>apiFetch<{count:number}>(`/business/notifications/unread-count?businessId=${id}`), enabled:enabled&&!!id });
  const items = bookings.data ?? [];
  const today = new Date().toDateString();
  const metrics = [
    ["Сегодня", items.filter(x=>new Date(x.starts_at).toDateString()===today).length],
    ["Ждут подтверждения", items.filter(x=>x.status==="PENDING").length],
    ["Непрочитанные сообщения", (conversations.data??[]).reduce((n,x)=>n+Number(x.unread_count),0)],
    ["Уведомления", notifications.data?.count??0],
  ];
  return <><div className="metrics">{metrics.map(([label,value])=><article key={label}><span>{label}</span><strong>{value}</strong></article>)}</div><section className="panel"><h2>Ближайшие бронирования</h2><BookingRows items={items.slice(0,6)}/></section></>;
}

function Bookings({ enabled, calendar }: { enabled:boolean; calendar:boolean }) {
  const [status,setStatus]=useState("");
  const id=useBusiness().activeBusinessId;
  const query=useQuery({queryKey:["business",id,"bookings",status],queryFn:()=>apiFetch<Booking[]>(`/business/bookings?businessId=${id}${status?`&status=${status}`:""}`),enabled:enabled&&!!id});
  return <section className="panel"><div className="toolbar"><div className="segments"><button className={calendar?"active":""}>День</button><button>Неделя</button><button>Повестка</button></div><select value={status} onChange={e=>setStatus(e.target.value)}><option value="">Все статусы</option><option value="PENDING">Ожидают</option><option value="CONFIRMED">Подтверждены</option><option value="COMPLETED">Завершены</option></select></div>{query.isLoading?<Empty text="Загрузка…"/>:<BookingRows items={query.data??[]} enabled={enabled}/>}</section>;
}

function BookingRows({items,enabled=true}:{items:Booking[];enabled?:boolean}) {
  const qc=useQueryClient();
  const action=useMutation({mutationFn:({id,status}:{id:string;status:string})=>apiFetch(`/business/bookings/${id}/status`,{method:"PATCH",body:JSON.stringify({status})}),onSuccess:()=>qc.invalidateQueries({queryKey:["bookings"]})});
  if(!items.length)return <Empty text="Бронирований пока нет"/>;
  return <div className="table"><div className="table-head"><span>Дата</span><span>Клиент</span><span>Код</span><span>Статус</span><span/></div>{items.map(x=><div className="table-row" key={x.id}><span>{format(new Date(x.starts_at),"d MMM, HH:mm",{locale:ru})}</span><b>{x.customer_name}</b><code>{x.confirmation_code}</code><span className={`badge ${x.status.toLowerCase()}`}>{x.status}</span><span className="actions">{enabled&&x.status==="PENDING"&&<><button onClick={()=>action.mutate({id:x.id,status:"CONFIRMED"})}>Подтвердить</button><button onClick={()=>action.mutate({id:x.id,status:"REJECTED"})}>Отклонить</button></>}</span></div>)}</div>;
}

function Messages({enabled}:{enabled:boolean}) {
  const [selected,setSelected]=useState<string>();
  const [draft,setDraft]=useState("");
  const qc=useQueryClient();
  const id=useBusiness().activeBusinessId;
  const conversations=useQuery({queryKey:["business",id,"conversations"],queryFn:()=>apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`),enabled:enabled&&!!id,refetchInterval:enabled&&!!id?5000:false});
  useEffect(()=>{if(!selected&&conversations.data?.[0])setSelected(conversations.data[0].id)},[conversations.data,selected]);
  const messages=useQuery({queryKey:["messages",selected],queryFn:()=>apiFetch<Message[]>(`/business/conversations/${selected}/messages`),enabled:enabled&&!!selected,refetchInterval:enabled?3000:false});
  const send=useMutation({mutationFn:()=>apiFetch(`/business/conversations/${selected}/messages`,{method:"POST",body:JSON.stringify({body:draft,clientMessageId:crypto.randomUUID()})}),onSuccess:()=>{setDraft("");qc.invalidateQueries({queryKey:["messages",selected]})}});
  return <div className="inbox"><aside>{(conversations.data??[]).map(c=><button className={selected===c.id?"selected":""} key={c.id} onClick={()=>setSelected(c.id)}><b>{c.subject||c.category}</b><small>{c.status}</small>{c.unread_count>0&&<i>{c.unread_count}</i>}</button>)}</aside><section><div className="messages">{(messages.data??[]).slice().reverse().map(m=><article className={m.sender_role==="BUSINESS"?"mine":""} key={m.id}><p>{m.body}</p><small>{format(new Date(m.sent_at),"HH:mm")}</small></article>)}</div><div className="composer"><textarea value={draft} onChange={e=>setDraft(e.target.value)} placeholder="Ответ клиенту…"/><button disabled={!draft.trim()||send.isPending} onClick={()=>send.mutate()}>Отправить</button></div></section></div>;
}

function Coupons({enabled}:{enabled:boolean}) {
  const qc=useQueryClient();
  const id=useBusiness().activeBusinessId;
  const query=useQuery({queryKey:["business",id,"coupons"],queryFn:()=>apiFetch<Coupon[]>(`/business/coupons?businessId=${id}`),enabled:enabled&&!!id});
  const change=useMutation({mutationFn:({id,action}:{id:string;action:string})=>apiFetch(`/business/coupons/${id}/${action}`,{method:"POST"}),onSuccess:()=>qc.invalidateQueries({queryKey:["coupons"]})});
  return <section className="panel">{(query.data??[]).length===0?<Empty text="Купонов пока нет"/>:<div className="cards">{query.data!.map(c=><article key={c.id}><span className="badge">{c.status}</span><h3>{c.title.ru??c.title.en??Object.values(c.title)[0]}</h3><p>{c.type.replaceAll("_"," ")}</p><small>до {format(new Date(c.expires_at),"d MMM yyyy",{locale:ru})}</small><div className="actions"><button onClick={()=>change.mutate({id:c.id,action:"activate"})}>Запустить</button><button onClick={()=>change.mutate({id:c.id,action:"pause"})}>Пауза</button></div></article>)}</div>}</section>;
}

function Notifications({enabled}:{enabled:boolean}) {
  const qc=useQueryClient();
  const id=useBusiness().activeBusinessId;
  const query=useQuery({queryKey:["business",id,"notifications"],queryFn:()=>apiFetch<Notification[]>(`/business/notifications?businessId=${id}`),enabled:enabled&&!!id,refetchInterval:enabled&&!!id?10000:false});
  const read=useMutation({mutationFn:(id:string)=>apiFetch(`/notifications/${id}/read`,{method:"POST"}),onSuccess:()=>qc.invalidateQueries({queryKey:["notifications"]})});
  const [pushState,setPushState]=useState("");
  return <><div className="toolbar"><button className="button" disabled={!enabled} onClick={()=>subscribeToWebPush().then(()=>setPushState("Push включён")).catch(e=>setPushState(e.message))}>Включить push в браузере</button><span>{pushState}</span></div><section className="panel notification-list">{(query.data??[]).map(n=><button key={n.id} className={n.read_at?"":"unread"} onClick={()=>read.mutate(n.id)}><span/><div><b>{n.title}</b><p>{n.body}</p><small>{format(new Date(n.created_at),"d MMM, HH:mm",{locale:ru})}</small></div></button>)}</section></>;
}
