"use client";

import Image from "next/image";
import Link from "next/link";
import { FormEvent, useEffect, useState } from "react";
import { Loader2 } from "lucide-react";
import { AuthCard } from "@/components/auth/auth-card";
import { PasswordInput } from "@/components/auth/password-input";
import {
  Alert,
  Button,
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
  Input,
  Label,
  Separator,
} from "@/components/ui";
import { pendingAuthEmail, rememberAuthEmail, rememberReturnTo, useAuth } from "@/lib/auth-context";
import { readRememberMePreference } from "@/lib/auth-persistence";
import { authErrorMessage, normalizeEmail, validEmail } from "@/lib/auth-utils";
import { cn } from "@/lib/utils";

function SocialGlyph({
  provider,
  className,
}: {
  provider: "Google" | "Apple";
  className?: string;
}) {
  const src =
    provider === "Google" ? "/branding/google.svg" : "/branding/apple.svg";
  return (
    <Image
      src={src}
      alt=""
      width={18}
      height={18}
      className={cn(
        "h-[18px] w-[18px] object-contain",
        provider === "Apple" && "social-apple-mark",
        className,
      )}
      unoptimized
      aria-hidden
    />
  );
}

export default function SignInPage() {
  const auth = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [rememberMe, setRememberMe] = useState(true);
  const [emailError, setEmailError] = useState("");
  const [passwordError, setPasswordError] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState<"email" | "Google" | "Apple" | null>(null);
  const [returnTo, setReturnTo] = useState("/overview");
  const [resetNotice, setResetNotice] = useState(false);
  const [confirmedNotice, setConfirmedNotice] = useState(false);

  const socialProviders =
    auth.socialProviders.length > 0
      ? auth.socialProviders
      : (["Google", "Apple"] as const);

  useEffect(() => {
    const params = new URLSearchParams(location.search);
    const next = params.get("returnTo") ?? "/overview";
    setReturnTo(next);
    rememberReturnTo(next);
    setResetNotice(params.get("reset") === "1");
    setConfirmedNotice(params.get("confirmed") === "1");
    setRememberMe(readRememberMePreference());
    const fromQuery = params.get("email");
    if (fromQuery) {
      const normalized = normalizeEmail(fromQuery);
      setEmail(normalized);
      rememberAuthEmail(normalized);
    } else {
      const saved = pendingAuthEmail();
      if (saved) setEmail(saved);
    }
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setError("");
    setEmailError("");
    setPasswordError("");

    let invalid = false;
    if (!validEmail(email)) {
      setEmailError("Введите корректный email.");
      invalid = true;
    }
    if (!password) {
      setPasswordError("Введите пароль.");
      invalid = true;
    }
    if (invalid) return;

    setPending("email");
    try {
      await auth.signIn(normalizeEmail(email), password, returnTo, rememberMe);
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setPending(null);
    }
  }

  async function social(provider: "Google" | "Apple") {
    setError("");
    setEmailError("");
    setPasswordError("");
    setPending(provider);
    try {
      await auth.socialSignIn(provider, returnTo, rememberMe);
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setPending(null);
    }
  }

  const busy = pending !== null;

  return (
    <AuthCard
      title="С возвращением"
      description="Войдите, чтобы управлять своим бизнесом в Ateno."
      footer={
        <>
          <Separator />
          <p className="text-center text-sm text-muted-foreground">
            Нет аккаунта?{" "}
            <Link
              href="/sign-up"
              scroll={false}
              className="font-semibold text-foreground underline-offset-4 transition-colors duration-150 hover:underline"
            >
              Создать аккаунт
            </Link>
          </p>
          <p className="text-center text-xs leading-relaxed text-muted-foreground">
            Продолжая, вы соглашаетесь с{" "}
            <Link
              href="/sign-in"
              scroll={false}
              className="underline underline-offset-2 hover:text-foreground"
            >
              условиями использования
            </Link>{" "}
            и{" "}
            <Link
              href="/sign-in"
              scroll={false}
              className="underline underline-offset-2 hover:text-foreground"
            >
              политикой конфиденциальности
            </Link>
            .
          </p>
        </>
      }
    >
      <Form onSubmit={submit} className="gap-4">
        <div className="grid gap-2.5">
          {socialProviders.includes("Google") ? (
            <Button
              type="button"
              variant="secondary"
              disabled={busy}
              onClick={() => void social("Google")}
            >
              {pending === "Google" ? (
                <Loader2 size={16} className="auth-spin" />
              ) : (
                <SocialGlyph provider="Google" />
              )}
              Продолжить с Google
            </Button>
          ) : null}
          {socialProviders.includes("Apple") ? (
            <Button
              type="button"
              variant="secondary"
              disabled={busy}
              onClick={() => void social("Apple")}
            >
              {pending === "Apple" ? (
                <Loader2 size={16} className="auth-spin" />
              ) : (
                <SocialGlyph provider="Apple" />
              )}
              Продолжить с Apple
            </Button>
          ) : null}
        </div>

        <div className="relative py-1">
          <Separator />
          <span className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 bg-card px-3 text-xs text-muted-foreground">
            или email
          </span>
        </div>

        {resetNotice ? (
          <Alert>
            Пароль обновлён. Войдите с новым паролем.
          </Alert>
        ) : null}
        {confirmedNotice ? (
          <Alert>
            Email подтверждён. Войдите с паролем, который задали при регистрации.
          </Alert>
        ) : null}

        <FormField>
          <FormItem>
            <FormLabel htmlFor="email">Email</FormLabel>
            <FormControl>
              <Input
                id="email"
                type="email"
                autoComplete="email"
                inputMode="email"
                placeholder="name@company.com"
                required
                value={email}
                aria-invalid={Boolean(emailError)}
                onChange={(e) => {
                  setEmail(e.target.value);
                  rememberAuthEmail(e.target.value);
                  if (emailError) setEmailError("");
                }}
              />
            </FormControl>
            <FormMessage>{emailError}</FormMessage>
          </FormItem>
        </FormField>

        <FormField>
          <FormItem>
            <div className="flex items-center justify-between gap-3">
              <FormLabel htmlFor="password">Пароль</FormLabel>
              <Link
                href="/forgot-password"
                scroll={false}
                className="text-sm font-medium text-foreground underline-offset-4 transition-colors duration-150 hover:underline"
              >
                Забыли пароль?
              </Link>
            </div>
            <FormControl>
              <PasswordInput
                id="password"
                autoComplete="current-password"
                placeholder="••••••••"
                required
                value={password}
                aria-invalid={Boolean(passwordError)}
                onChange={(e) => {
                  setPassword(e.target.value);
                  if (passwordError) setPasswordError("");
                }}
              />
            </FormControl>
            <FormMessage>{passwordError}</FormMessage>
          </FormItem>
        </FormField>

        <div className="flex items-center gap-2.5">
          <input
            id="remember-me"
            type="checkbox"
            checked={rememberMe}
            disabled={busy}
            onChange={(e) => setRememberMe(e.target.checked)}
            className="h-4 w-4 shrink-0 rounded border border-border accent-primary"
          />
          <Label htmlFor="remember-me" className="cursor-pointer font-normal text-muted-foreground">
            Запомнить меня
          </Label>
        </div>

        {error ? <Alert>{error}</Alert> : null}

        <Button type="submit" disabled={busy}>
          {pending === "email" ? (
            <>
              <Loader2 size={16} className="auth-spin" />
              Входим…
            </>
          ) : (
            "Войти"
          )}
        </Button>
      </Form>
    </AuthCard>
  );
}
