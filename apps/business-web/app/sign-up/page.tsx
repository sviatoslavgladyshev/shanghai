"use client";
import Link from "next/link";
import { FormEvent, useState } from "react";
import { AuthFrame } from "@/components/auth-frame";
import { Alert,Button,Input,Label } from "@/components/ui";
import { useAuth } from "@/lib/auth-context";
import { authErrorMessage,normalizeEmail,passwordError,validEmail } from "@/lib/auth-utils";
export default function SignUpPage(){
 const auth=useAuth();const[email,setEmail]=useState(""),[password,setPassword]=useState(""),[confirm,setConfirm]=useState(""),[error,setError]=useState(""),[pending,setPending]=useState(false);
 async function submit(e:FormEvent){e.preventDefault();setError("");if(!validEmail(email))return setError("Введите корректный email.");const problem=passwordError(password);if(problem)return setError(problem);if(password!==confirm)return setError("Пароли не совпадают.");setPending(true);try{await auth.signUp(normalizeEmail(email),password)}catch(e){setError(authErrorMessage(e))}finally{setPending(false)}}
 return <AuthFrame title="Создать аккаунт" description="Зарегистрируйте рабочий аккаунт. Мы отправим код подтверждения на email." footer={<Link href="/sign-in">Уже есть аккаунт? Войти</Link>}><form className="auth-form" onSubmit={submit}>{error&&<Alert>{error}</Alert>}<div><Label htmlFor="email">Email</Label><Input id="email" type="email" autoComplete="email" value={email} onChange={e=>setEmail(e.target.value)} required/></div><div><Label htmlFor="password">Пароль</Label><Input id="password" type="password" autoComplete="new-password" value={password} onChange={e=>setPassword(e.target.value)} required/><small>Минимум 10 символов, A–Z, a–z и цифра.</small></div><div><Label htmlFor="confirm">Повторите пароль</Label><Input id="confirm" type="password" autoComplete="new-password" value={confirm} onChange={e=>setConfirm(e.target.value)} required/></div><Button disabled={pending}>{pending?"Создаём…":"Создать аккаунт"}</Button></form></AuthFrame>
}
