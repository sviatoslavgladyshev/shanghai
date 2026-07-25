"use client";

import Link from "next/link";
import { FormEvent, useEffect, useState } from "react";
import { Loader2 } from "lucide-react";
import { AuthFrame } from "@/components/auth-frame";
import { Alert, Button, Input, Label } from "@/components/ui";
import { rememberReturnTo, useAuth } from "@/lib/auth-context";
import { authErrorMessage, normalizeEmail, validEmail } from "@/lib/auth-utils";

function GoogleGlyph() {
  return (
    <svg width="18" height="18" viewBox="0 0 24 24" aria-hidden>
      <path
        fill="#EA4335"
        d="M12 10.2v3.6h5.1c-.2 1.2-.9 2.2-1.9 2.9l3.1 2.4c1.8-1.7 2.9-4.1 2.9-7 0-.7-.1-1.3-.2-1.9H12z"
      />
      <path
        fill="#34A853"
        d="M6.6 14.3l-.8.6-2.4 1.9C5 19.1 8.2 21 12 21c2.4 0 4.4-.8 5.9-2.1l-3.1-2.4c-.8.6-1.9.9-2.8.9-2.2 0-4-1.5-4.7-3.5z"
      />
      <path
        fill="#4A90E2"
        d="M3.4 7.2C2.7 8.6 2.3 10.2 2.3 12s.4 3.4 1.1 4.8l3.2-2.5c-.2-.6-.3-1.3-.3-2.3 0-1 .1-1.7.3-2.3L3.4 7.2z"
      />
      <path
        fill="#FBBC05"
        d="M12 4.6c1.3 0 2.5.5 3.4 1.3l2.6-2.6C16.4 1.7 14.4 1 12 1 8.2 1 5 2.9 3.4 7.2l3.2 2.5C7.9 6.1 9.8 4.6 12 4.6z"
      />
    </svg>
  );
}

function AppleGlyph() {
  return (
    <svg width="18" height="18" viewBox="0 0 24 24" aria-hidden fill="currentColor">
      <path d="M16.4 12.7c0-2.1 1.7-3.1 1.8-3.2-1-1.4-2.5-1.6-3-1.7-1.3-.1-2.5.8-3.1.8-.7 0-1.7-.7-2.8-.7-1.4 0-2.8.9-3.5 2.2-1.5 2.6-.4 6.5 1.1 8.6.7 1 1.6 2.2 2.8 2.1 1.1 0 1.5-.7 2.9-.7s1.7.7 2.9.7c1.2 0 2-.9 2.7-1.9.8-1.2 1.2-2.3 1.2-2.4-.1 0-2.3-.9-2.3-3.8zM14.2 6.4c.6-.8 1.1-1.8.9-2.9-1 .1-2.1.7-2.7 1.5-.6.7-1.1 1.8-.9 2.8 1.1.1 2.1-.5 2.7-1.4z" />
    </svg>
  );
}

export default function SignInPage() {
  const auth = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState<"email" | "Google" | "Apple" | null>(null);
  const [returnTo, setReturnTo] = useState("/overview");

  useEffect(() => {
    const next = new URLSearchParams(location.search).get("returnTo") ?? "/overview";
    setReturnTo(next);
    rememberReturnTo(next);
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setError("");
    if (!validEmail(email)) {
      setError("Введите корректный email.");
      return;
    }
    setPending("email");
    try {
      await auth.signIn(normalizeEmail(email), password, returnTo);
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setPending(null);
    }
  }

  async function social(provider: "Google" | "Apple") {
    setError("");
    setPending(provider);
    try {
      await auth.socialSignIn(provider, returnTo);
    } catch (e) {
      setError(authErrorMessage(e));
      setPending(null);
    }
  }

  const busy = pending !== null;

  return (
    <AuthFrame
      title="Вход"
      description="Войдите в кабинет Ateno для бизнеса."
      footer={
        <>
          <Link href="/forgot-password">Забыли пароль?</Link>
          <span>
            Нет аккаунта? <Link href="/sign-up">Создать</Link>
          </span>
        </>
      }
    >
      <form onSubmit={submit} className="auth-form">
        {error ? <Alert>{error}</Alert> : null}

        {auth.socialProviders.length > 0 ? (
          <div className="auth-social">
            {auth.socialProviders.includes("Google") ? (
              <Button
                type="button"
                className="secondary"
                disabled={busy}
                onClick={() => void social("Google")}
              >
                {pending === "Google" ? <Loader2 size={16} className="auth-spin" /> : <GoogleGlyph />}
                Продолжить с Google
              </Button>
            ) : null}
            {auth.socialProviders.includes("Apple") ? (
              <Button
                type="button"
                className="secondary"
                disabled={busy}
                onClick={() => void social("Apple")}
              >
                {pending === "Apple" ? <Loader2 size={16} className="auth-spin" /> : <AppleGlyph />}
                Продолжить с Apple
              </Button>
            ) : null}
          </div>
        ) : null}

        {auth.socialProviders.length > 0 ? (
          <div className="auth-divider" role="separator">
            <span>или email</span>
          </div>
        ) : null}

        <div>
          <Label htmlFor="email">Email</Label>
          <Input
            id="email"
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
        </div>
        <div>
          <Label htmlFor="password">Пароль</Label>
          <Input
            id="password"
            type="password"
            autoComplete="current-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />
        </div>
        <Button disabled={busy || !email || !password}>
          {pending === "email" ? (
            <>
              <Loader2 size={16} className="auth-spin" />
              Входим…
            </>
          ) : (
            "Войти"
          )}
        </Button>
      </form>
    </AuthFrame>
  );
}
