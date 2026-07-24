"use client";
import Link from "next/link";
import { FormEvent, useEffect, useState } from "react";
import { AuthFrame } from "@/components/auth-frame";
import { Apple, Chrome } from "lucide-react";
import { Alert, Button, Input, Label } from "@/components/ui";
import { rememberReturnTo, useAuth } from "@/lib/auth-context";
import { authErrorMessage, normalizeEmail, validEmail } from "@/lib/auth-utils";

export default function SignInPage() {
  const auth = useAuth();
  const [email,setEmail]=useState(""), [password,setPassword]=useState("");
  const [error,setError]=useState(""), [pending,setPending]=useState(false);
  const [returnTo,setReturnTo]=useState("/overview");
  useEffect(()=>{
    const next=new URLSearchParams(location.search).get("returnTo")??"/overview";
    setReturnTo(next);
    rememberReturnTo(next);
  },[]);
  async function submit(event:FormEvent) {
    event.preventDefault(); setError("");
    if(!validEmail(email)){setError("Введите корректный email.");return}
    setPending(true);
    try { await auth.signIn(normalizeEmail(email),password,returnTo) }
    catch(e){setError(authErrorMessage(e))} finally {setPending(false)}
  }
  return <AuthFrame title="Вход для бизнеса" description="Войдите напрямую через защищённый аккаунт AWS Cognito."
    footer={<><Link href="/forgot-password">Забыли пароль?</Link><span>Нет аккаунта? <Link href="/sign-up">Создать</Link></span></>}>
    <form onSubmit={submit} className="auth-form">
      {error&&<Alert>{error}</Alert>}
      <div><Label htmlFor="email">Email</Label><Input id="email" type="email" autoComplete="email" required value={email} onChange={e=>setEmail(e.target.value)}/></div>
      <div><Label htmlFor="password">Пароль</Label><Input id="password" type="password" autoComplete="current-password" required value={password} onChange={e=>setPassword(e.target.value)}/></div>
      <Button disabled={pending||!email||!password}>{pending?"Входим…":"Войти"}</Button>
      {auth.socialProviders.map(provider=>
        <Button key={provider} type="button" className="secondary"
          onClick={()=>void auth.socialSignIn(provider,returnTo).catch(e=>setError(authErrorMessage(e)))}>
          {provider==="Google"?<Chrome size={18}/>:<Apple size={18}/>}
          Продолжить с {provider}
        </Button>)}
    </form>
  </AuthFrame>;
}
