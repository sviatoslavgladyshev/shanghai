"use client";
import { login } from "@/lib/auth";
export default function SignIn(){return <main className="content"><div className="card stack" style={{maxWidth:520,margin:"12vh auto"}}>
  <p className="muted">SECURE OPERATIONS</p><h1>Ateno Platform Admin</h1>
  <p>Cognito verifies your identity. The API separately verifies your active platform administrator record.</p>
  <button className="button" onClick={()=>void login()}>Continue with Cognito</button>
</div></main>}
