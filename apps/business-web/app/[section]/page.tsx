"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import { useParams } from "next/navigation";
import {
  Bell,
  CalendarRange,
  MessageCircle,
} from "lucide-react";
import { useAuth } from "@/lib/auth-context";
import { DashboardShell } from "@/components/dashboard-shell";
import { AttentionPanel } from "@/components/dashboard/attention-panel";
import { MetricCard } from "@/components/dashboard/metric-card";
import { UpcomingBookings } from "@/components/dashboard/upcoming-bookings";
import {
  apiFetch, Booking, Conversation, Coupon, DirectoryBusiness, Message, Notification,
} from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { PAGE_TITLES } from "@/lib/nav-config";
import { bookingStatusLabel, bookingStatusTone } from "@/lib/booking-labels";
import { useEffect, useMemo, useState } from "react";
import { subscribeToWebPush } from "@/lib/web-push";
import { ScanPanel } from "@/components/scan-panel";
import { CatalogPanel } from "@/components/catalog-panel";
import { PeerSocialPanel } from "@/components/peer-social-panel";
import { AnalyticsPanel } from "@/components/analytics-panel";
import { ThemeToggle } from "@/lib/theme";
import { Badge } from "@/components/ui";
import { cn } from "@/lib/utils";

const titles = PAGE_TITLES;

function Empty({ text }: { text: string }) {
  return <div className="empty">{text}</div>;
}

export default function DashboardSection() {
  const section = String(useParams().section);
  const auth = useAuth();
  const authenticated = auth.isAuthenticated && !auth.isLoading;
  return (
    <DashboardShell>
      {section !== "overview" && section !== "scan" ? (
        <div className="mb-5">
          <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground sm:text-3xl">
            {titles[section] ?? section}
          </h1>
        </div>
      ) : null}
      {section === "overview" && <Overview enabled={authenticated}/>}
      {(section === "bookings" || section === "calendar") && <Bookings enabled={authenticated} calendar={section === "calendar"}/>}
      {section === "scan" && <ScanPanel enabled={authenticated}/>}
      {section === "catalog" && <CatalogPanel enabled={authenticated}/>}
      {section === "messages" && <Messages enabled={authenticated}/>}
      {section === "coupons" && <Coupons enabled={authenticated}/>}
      {section === "notifications" && <Notifications enabled={authenticated}/>}
      {["services","staff","locations","customers","availability"].includes(section) && <OperationalSection section={section} enabled={authenticated}/>}
      {section === "analytics" && <AnalyticsPanel enabled={authenticated}/>}
      {section==="settings"&&<BusinessSettings enabled={authenticated}/>}
    </DashboardShell>
  );
}

function OperationalSection({section,enabled}:{section:string;enabled:boolean}){
 const id=useBusiness().activeBusinessId;
 const endpoint=section==="customers"?`/businesses/${id}/customers`:
   section==="availability"?`/businesses/${id}/locations`:`/businesses/${id}/${section}`;
 const query=useQuery({queryKey:["business",id,section],queryFn:()=>apiFetch<Record<string,unknown>[]|Record<string,unknown>>(endpoint),enabled:enabled&&!!id});
 if(query.isLoading)return <section className="panel"><Empty text="Загрузка данных…"/></section>;
 if(query.error)return <section className="panel"><p className="auth-alert error">{query.error.message}</p></section>;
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
 return <div className="settings-grid"><section className="panel"><h2>Профиль пользователя</h2><dl className="profile-list"><div><dt>Имя</dt><dd>{profile.data?.user.displayName||"—"}</dd></div><div><dt>Email</dt><dd>{profile.data?.user.email||"—"}</dd></div><div><dt>Cognito sub</dt><dd><code>{profile.data?.user.sub}</code></dd></div><div><dt>Роль</dt><dd>{business.role}</dd></div></dl><div className="theme-settings"><h3>Оформление</h3><p className="muted-line">Светлая, тёмная или как в системе</p><ThemeToggle/></div><a className="button" href="/settings/team">Команда и доступ</a></section>
 <section className="panel"><h2>Настройки бизнеса</h2>{data&&<form className="settings-form" onSubmit={event=>{event.preventDefault();save.mutate(Object.fromEntries(new FormData(event.currentTarget)) as Record<string,string>)}}>
 {([["name","Название"],["category","Категория"],["countryRegion","Страна / регион"],["city","Город"],["address","Адрес"],["contactEmail","Email"],["phone","Телефон"],["timezone","Часовой пояс"]] as const).map(([name,label])=><label key={name}>{label}<input name={name} className="input" defaultValue={String(data[name]??"")}/></label>)}
 <label>Описание<textarea name="description" className="input" rows={4} defaultValue={String(data.description??"")}/></label>{message&&<p>{message}</p>}<button className="button" disabled={save.isPending}>Сохранить</button></form>}</section></div>
}

function Overview({ enabled }: { enabled: boolean }) {
  const id = useBusiness().activeBusinessId;
  const bookings = useQuery({
    queryKey: ["business", id, "bookings"],
    queryFn: () => apiFetch<Booking[]>(`/business/bookings?businessId=${id}`),
    enabled: enabled && !!id,
  });
  const conversations = useQuery({
    queryKey: ["business", id, "conversations"],
    queryFn: () =>
      apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`),
    enabled: enabled && !!id,
  });
  const notifications = useQuery({
    queryKey: ["business", id, "notification-count"],
    queryFn: () =>
      apiFetch<{ count: number }>(
        `/business/notifications/unread-count?businessId=${id}`,
      ),
    enabled: enabled && !!id,
  });

  const items = bookings.data ?? [];
  const today = new Date().toDateString();
  const todayCount = items.filter(
    (x) => new Date(x.starts_at).toDateString() === today,
  ).length;
  const pendingCount = items.filter((x) => x.status === "PENDING").length;
  const unreadMessages = (conversations.data ?? []).reduce(
    (n, x) => n + Number(x.unread_count),
    0,
  );
  const unreadNotifications = notifications.data?.count ?? 0;

  const attention = useMemo(() => {
    const rows = [];
    if (pendingCount > 0) {
      rows.push({
        id: "pending-bookings",
        title: `${pendingCount} бронирований ждут подтверждения`,
        description: "Требуют действия",
        href: "/bookings",
      });
    }
    if (unreadMessages > 0) {
      rows.push({
        id: "unread-messages",
        title: `${unreadMessages} непрочитанных сообщений`,
        description: "Открыть сообщения",
        href: "/messages",
      });
    }
    if (unreadNotifications > 0) {
      rows.push({
        id: "unread-notifications",
        title: `${unreadNotifications} новых уведомлений`,
        description: "За последние обновления",
        href: "/notifications",
      });
    }
    return rows;
  }, [pendingCount, unreadMessages, unreadNotifications]);

  const upcoming = items
    .filter((x) => {
      const status = x.status.toUpperCase();
      return status === "PENDING" || status === "CONFIRMED" || status === "CHECKED_IN";
    })
    .slice()
    .sort(
      (a, b) =>
        new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime(),
    )
    .slice(0, 6);

  const todayLabel = format(new Date(), "d MMMM yyyy", { locale: ru });

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <p className="m-0 text-sm text-muted-foreground sm:text-base">
            Сводка по вашему бизнесу на сегодня.
          </p>
        </div>
        <p className="text-sm text-muted-foreground">{todayLabel}</p>
      </div>

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <MetricCard
          label="Бронирования сегодня"
          value={todayCount}
          icon={CalendarRange}
          hint="На сегодня"
          href="/bookings"
        />
        <MetricCard
          label="Ожидают подтверждения"
          value={pendingCount}
          icon={CalendarRange}
          hint="Требуют действия"
          href="/bookings"
        />
        <MetricCard
          label="Непрочитанные сообщения"
          value={unreadMessages}
          icon={MessageCircle}
          hint="Открыть сообщения"
          href="/messages"
        />
        <MetricCard
          label="Новые уведомления"
          value={unreadNotifications}
          icon={Bell}
          hint="За последние 24 часа"
          href="/notifications"
        />
      </div>

      <AttentionPanel items={attention} />
      <UpcomingBookings items={upcoming} enabled={enabled} />
    </div>
  );
}

function Bookings({ enabled, calendar }: { enabled:boolean; calendar:boolean }) {
  const [status,setStatus]=useState("");
  const id=useBusiness().activeBusinessId;
  const query=useQuery({queryKey:["business",id,"bookings",status],queryFn:()=>apiFetch<Booking[]>(`/business/bookings?businessId=${id}${status?`&status=${status}`:""}`),enabled:enabled&&!!id});
  return <section className="panel"><div className="toolbar"><div className="segments"><button className={calendar?"active":""}>День</button><button>Неделя</button><button>Повестка</button></div><select value={status} onChange={e=>setStatus(e.target.value)}><option value="">Все статусы</option><option value="PENDING">Ожидают</option><option value="CONFIRMED">Подтверждены</option><option value="CHECKED_IN">Отмечены</option><option value="COMPLETED">Завершены</option></select></div>{query.isLoading?<Empty text="Загрузка…"/>:<BookingRows items={query.data??[]} enabled={enabled}/>}</section>;
}

function BookingRows({items,enabled=true}:{items:Booking[];enabled?:boolean}) {
  const qc=useQueryClient();
  const businessId=useBusiness().activeBusinessId;
  const action=useMutation({
    mutationFn:({id,status}:{id:string;status:string})=>apiFetch(`/business/bookings/${id}/status`,{method:"PATCH",body:JSON.stringify({status})}),
    onSuccess:()=>qc.invalidateQueries({queryKey:["business",businessId,"bookings"]}),
  });
  if(!items.length)return <Empty text="Бронирований пока нет"/>;
  return <div className="table"><div className="table-head"><span>Дата</span><span>Клиент</span><span>Код</span><span>Статус</span><span/></div>{items.map(x=><div className="table-row" key={x.id}><span>{format(new Date(x.starts_at),"d MMM, HH:mm",{locale:ru})}</span><b>{x.customer_name}</b><code className="text-muted-foreground">{x.confirmation_code}</code><Badge className={cn("border w-fit", bookingStatusTone(x.status))}>{bookingStatusLabel(x.status)}</Badge><span className="actions">{enabled&&x.status==="PENDING"&&<><button onClick={()=>action.mutate({id:x.id,status:"CONFIRMED"})}>Подтвердить</button><button onClick={()=>action.mutate({id:x.id,status:"REJECTED"})}>Отклонить</button></>}{enabled&&x.status==="CONFIRMED"&&<button onClick={()=>action.mutate({id:x.id,status:"CHECKED_IN"})}>Отметить</button>}</span></div>)}</div>;
}

function Messages({enabled}:{enabled:boolean}) {
  const [selected,setSelected]=useState<string>();
  const [draft,setDraft]=useState("");
  const [kind,setKind]=useState<"ALL"|"CUSTOMER"|"B2B">("ALL");
  const [composeOpen,setComposeOpen]=useState(false);
  const [search,setSearch]=useState("");
  const [peerId,setPeerId]=useState("");
  const [firstMessage,setFirstMessage]=useState("");
  const [editingId,setEditingId]=useState<string>();
  const [uploading,setUploading]=useState(false);
  const qc=useQueryClient();
  const id=useBusiness().activeBusinessId;
  const conversations=useQuery({
    queryKey:["business",id,"conversations",kind],
    queryFn:()=>apiFetch<Conversation[]>(`/business/conversations?businessId=${id}&kind=${kind}`),
    enabled:enabled&&!!id,
    refetchInterval:enabled&&!!id?4000:false,
  });
  const directory=useQuery({
    queryKey:["business",id,"directory",search],
    queryFn:()=>apiFetch<DirectoryBusiness[]>(`/business/directory?businessId=${id}&search=${encodeURIComponent(search)}`),
    enabled:enabled&&!!id&&composeOpen,
  });
  useEffect(()=>{
    if(!conversations.data?.length){setSelected(undefined);return;}
    if(!selected||!conversations.data.some(c=>c.id===selected))setSelected(conversations.data[0].id);
  },[conversations.data,selected]);
  useEffect(()=>{
    if(!enabled||!selected||!id)return;
    void apiFetch(`/business/conversations/${selected}/read?businessId=${id}`,{
      method:"POST",
      body:JSON.stringify({businessId:id}),
    }).then(()=>{
      void qc.invalidateQueries({queryKey:["business",id,"conversations"]});
    }).catch(()=>undefined);
  },[enabled,selected,id,qc]);
  const messages=useQuery({
    queryKey:["messages",selected],
    queryFn:()=>apiFetch<Message[]>(`/business/conversations/${selected}/messages`),
    enabled:enabled&&!!selected,
    refetchInterval:enabled?2500:false,
  });
  const send=useMutation({
    mutationFn:async()=>{
      if(editingId){
        return apiFetch(`/business/conversations/${selected}/messages/${editingId}`,{
          method:"PATCH",
          body:JSON.stringify({body:draft}),
        });
      }
      return apiFetch(`/business/conversations/${selected}/messages?businessId=${id}`,{
        method:"POST",
        body:JSON.stringify({body:draft,clientMessageId:crypto.randomUUID()}),
      });
    },
    onSuccess:()=>{
      setDraft("");
      setEditingId(undefined);
      void qc.invalidateQueries({queryKey:["messages",selected]});
      void qc.invalidateQueries({queryKey:["business",id,"conversations"]});
    },
  });
  const startB2b=useMutation({
    mutationFn:()=>apiFetch<Conversation>(`/business/conversations`,{
      method:"POST",
      body:JSON.stringify({
        businessId:id,
        peerBusinessId:peerId,
        message:firstMessage,
        clientMessageId:crypto.randomUUID(),
        category:"SUPPLIER",
        subject:"B2B",
      }),
    }),
    onSuccess:(row)=>{
      setComposeOpen(false);
      setFirstMessage("");
      setPeerId("");
      setSearch("");
      setKind("B2B");
      setSelected(row.id);
      void qc.invalidateQueries({queryKey:["business",id,"conversations"]});
    },
  });
  async function uploadAttachment(file:File){
    if(!selected||!id)return;
    setUploading(true);
    try{
      const mimeType=file.type||"application/pdf";
      const presign=await apiFetch<{attachmentId:string;uploadUrl:string}>(
        `/business/conversations/${selected}/attachments/presign?businessId=${id}`,
        {method:"POST",body:JSON.stringify({fileName:file.name,mimeType,sizeBytes:file.size})}
      );
      const put=await fetch(presign.uploadUrl,{method:"PUT",headers:{"content-type":mimeType},body:file});
      if(!put.ok)throw new Error("Не удалось загрузить файл");
      const messageType=mimeType.startsWith("image/")?"IMAGE":mimeType.startsWith("video/")?"VIDEO":mimeType.startsWith("audio/")?"VOICE":"FILE";
      await apiFetch(`/business/conversations/${selected}/messages?businessId=${id}`,{
        method:"POST",
        body:JSON.stringify({
          body:"",
          clientMessageId:crypto.randomUUID(),
          attachmentIds:[presign.attachmentId],
          messageType,
        }),
      });
      void qc.invalidateQueries({queryKey:["messages",selected]});
      void qc.invalidateQueries({queryKey:["business",id,"conversations"]});
    } finally {
      setUploading(false);
    }
  }
  const selectedConversation=conversations.data?.find(c=>c.id===selected);
  return <>
    <div className="toolbar">
      <div className="segments">
        <button className={kind==="ALL"?"active":""} onClick={()=>setKind("ALL")}>Все</button>
        <button className={kind==="CUSTOMER"?"active":""} onClick={()=>setKind("CUSTOMER")}>Клиенты</button>
        <button className={kind==="B2B"?"active":""} onClick={()=>setKind("B2B")}>Бизнесы</button>
      </div>
      <button className="button" onClick={()=>setComposeOpen(v=>!v)}>Написать бизнесу</button>
    </div>
    {composeOpen&&<section className="panel b2b-compose">
      <h2>Новый чат с бизнесом</h2>
      <p className="scan-hint">Для поставщиков, партнёров и других организаций на Ateno.</p>
      <input className="input" value={search} onChange={e=>setSearch(e.target.value)} placeholder="Поиск бизнеса…"/>
      <div className="choice-list">
        {(directory.data??[]).map(b=><button key={b.id} type="button" className={peerId===b.id?"selected":""} onClick={()=>setPeerId(b.id)}>
          <span>
            <b>{b.name}</b>
            <small>
              {[b.category,b.city].filter(Boolean).join(" · ")||"Бизнес"}
              {typeof b.peerReviewCount==="number"&&b.peerReviewCount>0?` · B2B ★ ${b.peerRating??0} (${b.peerReviewCount})`:""}
              {typeof b.score==="number"&&b.score>=12?" · рекомендован":""}
              {b.hadB2bConversation?" · уже писали":""}
            </small>
          </span>
          <small>{peerId===b.id?"Выбран":"Выбрать"}</small>
        </button>)}
      </div>
      <textarea className="input" rows={3} value={firstMessage} onChange={e=>setFirstMessage(e.target.value)} placeholder="Первое сообщение…"/>
      <button className="button" disabled={!peerId||!firstMessage.trim()||startB2b.isPending} onClick={()=>startB2b.mutate()}>
        {startB2b.isPending?"Отправка…":"Начать переписку"}
      </button>
      {startB2b.error&&<p className="auth-alert error">{(startB2b.error as Error).message}</p>}
    </section>}
    <div className="inbox">
      <aside>
        {(conversations.data??[]).map(c=>
          <button className={selected===c.id?"selected":""} key={c.id} onClick={()=>setSelected(c.id)}>
            <b>{c.counterpart_name||c.subject||c.category}</b>
            <small>{c.peer_online?"в сети":"не в сети"} · {c.kind==="B2B"?"Бизнес":"Клиент"} · {c.last_message||c.status}</small>
            {c.unread_count>0&&<i>{c.unread_count}</i>}
          </button>
        )}
        {!conversations.data?.length&&<div className="empty">Диалогов пока нет</div>}
      </aside>
      <section>
        {selectedConversation&&<div className="presence"><i className={selectedConversation.peer_online?"on":""}/><span>{selectedConversation.peer_online?"Собеседник в сети":selectedConversation.peer_last_seen_at?`Был(а) ${format(new Date(selectedConversation.peer_last_seen_at),"d MMM, HH:mm",{locale:ru})}`:"Не в сети"}</span><span className="enc-badge">Соединение защищено</span></div>}
        {selectedConversation?.kind==="B2B"&&id&&selectedConversation.counterpart_business_id&&(
          <PeerSocialPanel
            businessId={id}
            subjectBusinessId={selectedConversation.counterpart_business_id}
            subjectName={selectedConversation.counterpart_name||selectedConversation.subject||"Партнёр"}
          />
        )}
        <div className="messages">
          {(messages.data??[]).slice().reverse().map(m=>{
            const mine=selectedConversation?.kind==="B2B"
              ? m.sender_business_id===id
              : m.sender_role==="BUSINESS";
            const deleted=Boolean(m.deleted||m.deleted_at);
            let location: {lat?:number;lng?:number;label?:string}|null=null;
            if(!deleted&&m.message_type==="LOCATION"){
              try{location=JSON.parse(m.body||"{}");}catch{location=null;}
            }
            return <article className={mine?"mine":""} key={m.id} onDoubleClick={()=>{
              if(!mine||deleted)return;
              setEditingId(m.id);
              setDraft(m.body||"");
            }}>
              {deleted?<p className="msg-deleted">Сообщение удалено</p>:null}
              {!deleted&&location?<p><b>{location.label||"Геолокация"}</b><br/><a href={`https://uri.amap.com/marker?position=${location.lng},${location.lat}`} target="_blank" rel="noreferrer">Открыть на карте</a></p>:null}
              {!deleted&&!location&&m.body?<p>{m.body}</p>:null}
              {!deleted&&(m.attachments??[]).map(a=>{
                if(a.mime_type.startsWith("image/")&&a.download_url){
                  return <img key={a.id} src={a.download_url} alt={a.file_name}/>;
                }
                if(a.mime_type.startsWith("video/")&&a.download_url){
                  return <video key={a.id} src={a.download_url} controls/>;
                }
                return <a key={a.id} href={a.download_url} target="_blank" rel="noreferrer">{a.mime_type.startsWith("audio/")?"🎤 Голосовое":`📎 ${a.file_name}`}</a>;
              })}
              <small>
                {format(new Date(m.sent_at),"HH:mm")}
                {m.edited_at&&!deleted?" · изменено":""}
                {deleted?" · удалено":""}
                {m.encrypted?" · 🔒":""}
              </small>
              {mine&&!deleted&&<div className="msg-actions">
                <button type="button" onClick={()=>{setEditingId(m.id);setDraft(m.body||"");}}>Править</button>
                <button type="button" onClick={()=>void apiFetch(`/business/conversations/${selected}/messages/${m.id}`,{method:"DELETE"}).then(()=>qc.invalidateQueries({queryKey:["messages",selected]}))}>Удалить</button>
              </div>}
            </article>;
          })}
        </div>
        <div className="composer-tools">
          <label className="button">
            Фото / видео
            <input hidden type="file" accept="image/*,video/*" disabled={!selected||uploading} onChange={e=>{
              const file=e.target.files?.[0];
              if(file)void uploadAttachment(file);
              e.currentTarget.value="";
            }}/>
          </label>
          <label className="button">
            Файл / голос
            <input hidden type="file" accept="audio/*,application/pdf" disabled={!selected||uploading} onChange={e=>{
              const file=e.target.files?.[0];
              if(file)void uploadAttachment(file);
              e.currentTarget.value="";
            }}/>
          </label>
          {editingId&&<button type="button" onClick={()=>{setEditingId(undefined);setDraft("");}}>Отменить правку</button>}
        </div>
        <div className="composer">
          <textarea
            value={draft}
            onChange={e=>setDraft(e.target.value)}
            placeholder={editingId?"Изменить сообщение…":selectedConversation?.kind==="B2B"?"Сообщение бизнесу…":"Ответ клиенту…"}
          />
          <button disabled={(!draft.trim()&&!editingId)||send.isPending||!selected} onClick={()=>send.mutate()}>
            {editingId?"Сохранить":"Отправить"}
          </button>
        </div>
      </section>
    </div>
  </>;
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
