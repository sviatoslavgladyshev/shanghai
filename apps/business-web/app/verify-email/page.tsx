"use client";
import { FormEvent, useEffect, useState } from "react";
import { AuthFrame } from "@/components/auth-frame";
import { Alert, Button, InputOTP, Label } from "@/components/ui";
import { pendingAuthEmail, useAuth } from "@/lib/auth-context";
import { authErrorMessage } from "@/lib/auth-utils";

export default function VerifyEmail() {
  const auth = useAuth();
  const [code, setCode] = useState("");
  const [email, setEmail] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);
  const [cooldown, setCooldown] = useState(0);
  useEffect(() => setEmail(pendingAuthEmail()), []);
  useEffect(() => {
    if (!cooldown) return;
    const id = setTimeout(() => setCooldown(cooldown - 1), 1000);
    return () => clearTimeout(id);
  }, [cooldown]);
  async function submit(event: FormEvent) {
    event.preventDefault();
    if (pending) return;
    setPending(true);
    setError("");
    try {
      await auth.confirmSignUp(code);
    } catch (caught) {
      const direct = caught instanceof Error &&
        (caught.message.startsWith("Автоматический") ||
         caught.message.startsWith("Cognito"));
      setError(direct ? caught.message : authErrorMessage(caught));
      setPending(false);
    }
  }
  async function resend() {
    setError("");
    try {
      await auth.resendConfirmationCode();
      setCooldown(60);
    } catch (caught) {
      setError(authErrorMessage(caught));
    }
  }
  const status = auth.confirmationStage === "signing-in"
    ? "Входим в аккаунт…"
    : auth.confirmationStage === "loading-workspace"
      ? "Загружаем рабочее пространство…"
      : pending ? "Проверяем код…" : "Подтвердить";
  return <AuthFrame title="Подтвердите email"
    description={`Введите шестизначный код, отправленный на ${email || "ваш email"}.`}>
    <form className="auth-form" onSubmit={submit}>
      {error && <Alert>{error}</Alert>}
      <div><Label htmlFor="code">Код подтверждения</Label>
        <InputOTP id="code" value={code} disabled={pending}
          onChange={event => setCode(event.target.value.replace(/\D/g, ""))} required/>
      </div>
      <Button disabled={pending || code.length !== 6}>{status}</Button>
      <Button type="button" className="secondary" disabled={pending || cooldown > 0}
        onClick={() => void resend()}>
        {cooldown ? `Повторно через ${cooldown}с` : "Отправить новый код"}
      </Button>
    </form>
  </AuthFrame>;
}
