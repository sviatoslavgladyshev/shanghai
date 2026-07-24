"use client";
import {FormEvent,useState} from "react";import {useRouter} from "next/navigation";
import {apiFetch} from "@/lib/api";import {useBusiness} from "@/lib/business-context";
export default function BusinessOnboarding(){const router=useRouter();const business=useBusiness();const [error,setError]=useState("");const [saving,setSaving]=useState(false);
async function submit(event:FormEvent<HTMLFormElement>){event.preventDefault();setSaving(true);setError("");
 const data=Object.fromEntries(new FormData(event.currentTarget));try{
  const result=await apiFetch<{business:{id:string}}>("/businesses",{method:"POST",body:JSON.stringify(data)});
  localStorage.setItem("ateno.lastBusinessId",result.business.id);
  await business.refreshBusinesses();router.replace("/overview");
 }catch(e){setError(e instanceof Error?e.message:String(e));setSaving(false)}}
return <main className="auth-page"><section className="auth-card" style={{maxWidth:760}}><span className="eyebrow">НОВЫЙ БИЗНЕС</span><h1>Создайте рабочее пространство</h1><p>Вы автоматически станете владельцем сразу после создания.</p>
<form className="auth-form" onSubmit={submit}><label>Название<input name="name" required minLength={2}/></label>
<div className="form-grid"><label>Категория<input name="category" required placeholder="Ресторан, клиника…"/></label><label>Страна или регион<input name="countryRegion" required defaultValue="China"/></label>
<label>Город<input name="city" required/></label><label>Адрес<input name="address"/></label>
<label>Контактный email<input name="contactEmail" type="email" required/></label><label>Телефон<input name="phone"/></label>
<label>Часовой пояс<input name="timezone" required defaultValue="Asia/Shanghai"/></label></div>
<label>Описание<textarea name="description" rows={4}/></label>{error&&<p className="auth-error">{error}</p>}
<button className="primary-button" disabled={saving}>{saving?"Создаём…":"Создать бизнес"}</button></form></section></main>}
