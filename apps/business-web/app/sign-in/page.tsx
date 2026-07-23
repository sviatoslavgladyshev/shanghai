import Link from "next/link";
import { Building2 } from "lucide-react";

export default function SignInPage() {
  return (
    <main className="grid min-h-screen place-items-center bg-[var(--surface)] p-6">
      <section className="card w-full max-w-md p-7">
        <div className="mb-6 flex items-center gap-3">
          <div className="grid size-11 place-items-center rounded-xl bg-black text-white"><Building2 size={21}/></div>
          <div><b>Ateno Business</b><p className="m-0 text-xs text-slate-500">商户管理平台 · Business portal</p></div>
        </div>
        <h1 className="text-2xl font-bold">登录 · Sign in</h1>
        <p className="mb-6 text-sm text-slate-500">Use your business account to manage listings for foreign visitors.</p>
        <form className="space-y-4">
          <label className="block"><span className="mb-2 block text-sm font-semibold">邮箱 · Email</span><input className="input" type="email" required placeholder="owner@example.cn"/></label>
          <label className="block"><span className="mb-2 block text-sm font-semibold">密码 · Password</span><input className="input" type="password" required placeholder="••••••••"/></label>
          <Link className="button w-full no-underline" href="/">登录并继续 · Continue</Link>
        </form>
        <p className="mt-5 text-center text-xs text-slate-500">Demo authentication screen. Firebase Auth wiring is the next backend phase.</p>
      </section>
    </main>
  );
}
