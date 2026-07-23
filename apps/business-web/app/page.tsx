"use client";

import { useState } from "react";
import { Building2, Check, Eye, Languages, MapPin, ShieldCheck } from "lucide-react";
import { demoBusiness, onboardingSteps } from "@/lib/demo-business";

export default function BusinessFoundation() {
  const [submitted, setSubmitted] = useState(false);
  const [nameZh, setNameZh] = useState(demoBusiness.names.zhHans);
  const [nameEn, setNameEn] = useState(demoBusiness.names.en);
  const [nameRu, setNameRu] = useState(demoBusiness.names.ru);

  return (
    <main className="min-h-screen bg-[var(--surface)]">
      <header className="border-b bg-white">
        <div className="mx-auto flex max-w-7xl items-center justify-between px-6 py-4">
          <div className="flex items-center gap-3"><div className="grid size-10 place-items-center rounded-xl bg-black text-white"><Building2 size={20}/></div><div><b>Ateno Business</b><p className="m-0 text-xs text-slate-500">让俄语游客更容易找到您</p></div></div>
          <button className="rounded-lg border px-3 py-2 text-sm">中文简体 · EN</button>
        </div>
      </header>

      <div className="mx-auto grid max-w-7xl gap-6 px-6 py-8 lg:grid-cols-[250px_1fr_360px]">
        <aside className="card h-fit p-4">
          <p className="mb-4 text-xs font-bold uppercase tracking-wider text-slate-400">入驻进度 · Onboarding</p>
          <div className="space-y-4">{onboardingSteps.map((step) => (
            <div className="flex gap-3" key={step.id}>
              <div className={`grid size-7 shrink-0 place-items-center rounded-full ${step.status === "complete" ? "bg-green-100 text-green-700" : step.status === "current" ? "bg-black text-white" : "bg-slate-100 text-slate-400"}`}>{step.status === "complete" ? <Check size={15}/> : onboardingSteps.indexOf(step) + 1}</div>
              <div><p className="m-0 text-sm font-semibold">{step.title}</p><p className="m-0 mt-1 text-xs leading-5 text-slate-500">{step.description}</p></div>
            </div>
          ))}</div>
        </aside>

        <section>
          <div className="mb-6"><span className="rounded-full bg-amber-100 px-3 py-1 text-xs font-semibold text-amber-800">演示数据 · DEMO DATA</span><h1 className="mb-2 mt-4 text-3xl font-bold">完善商户资料</h1><p className="text-slate-500">Complete your profile. Progress is persisted after Firebase is connected.</p></div>
          <div className="card space-y-5 p-6">
            <label className="block"><span className="mb-2 block text-sm font-semibold">中文名称</span><input className="input" value={nameZh} onChange={e => setNameZh(e.target.value)}/></label>
            <label className="block"><span className="mb-2 block text-sm font-semibold">English name</span><input className="input" value={nameEn} onChange={e => setNameEn(e.target.value)}/></label>
            <label className="block"><span className="mb-2 flex items-center gap-2 text-sm font-semibold">俄语名称 <Languages size={15}/></span><input className="input" value={nameRu} onChange={e => setNameRu(e.target.value)}/><span className="mt-2 block text-xs text-amber-700">机器翻译建议 · Machine-generated suggestion — please review</span></label>
            <label className="block"><span className="mb-2 block text-sm font-semibold">中文地址</span><input className="input" defaultValue={demoBusiness.addressZhHans}/></label>
            <div className="grid gap-4 sm:grid-cols-2">
              <label className="block"><span className="mb-2 block text-sm font-semibold">支付方式</span><select className="input" defaultValue="all"><option value="all">Alipay, WeChat Pay, Foreign cards</option></select></label>
              <label className="block"><span className="mb-2 block text-sm font-semibold">外语服务</span><select className="input" defaultValue="en"><option value="en">中文, English</option></select></label>
            </div>
            <div className="flex items-center justify-between rounded-xl bg-green-50 p-4 text-sm"><span className="flex items-center gap-2 font-semibold text-green-800"><ShieldCheck size={18}/> 接待外国顾客 · Foreigners accepted</span><input type="checkbox" defaultChecked/></div>
            <div className="flex justify-end gap-3 border-t pt-5"><button className="rounded-xl border px-4 py-2 font-semibold">保存草稿</button><button className="button" onClick={() => setSubmitted(true)}>{submitted ? "已提交审核 · Submitted" : "提交审核 · Submit"}</button></div>
          </div>
        </section>

        <aside>
          <div className="mb-3 flex items-center gap-2 font-semibold"><Eye size={18}/> Consumer app preview</div>
          <div className="sticky top-6 rounded-[2rem] bg-black p-2 shadow-2xl">
            <div className="overflow-hidden rounded-[1.55rem] bg-white">
              <div className="h-52 bg-gradient-to-br from-[#0f766e] to-[#0284c7]"/>
              <div className="space-y-3 p-5">
                <div><h2 className="m-0 text-xl font-bold">{nameRu}</h2><p className="m-0 mt-1 font-semibold">{nameZh}</p><p className="m-0 text-xs text-slate-500">{nameEn}</p></div>
                <p className="text-sm">★ 4.7 · 96 отзывов · ¥¥¥</p>
                <div className="rounded-xl bg-slate-50 p-3"><span className="flex items-center gap-2 text-xs text-slate-500"><MapPin size={14}/> Адрес на китайском</span><b className="mt-2 block">{demoBusiness.addressZhHans}</b></div>
                <div className="rounded-xl bg-green-50 p-3 text-sm font-semibold text-green-800">✓ Принимают иностранцев<br/>✓ Говорят по-английски</div>
              </div>
            </div>
          </div>
        </aside>
      </div>
    </main>
  );
}
