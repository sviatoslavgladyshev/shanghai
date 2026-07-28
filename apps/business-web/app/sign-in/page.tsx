"use client";

import Image from "next/image";
import Link from "next/link";
import { FormEvent, useEffect, useState } from "react";
import { Building2, Loader2 } from "lucide-react";
import { AuthBrandPanel } from "@/components/auth/auth-brand-panel";
import { PasswordInput } from "@/components/auth/password-input";
import { ThemeMenu } from "@/components/auth/theme-menu";
import {
  Alert,
  Badge,
  Button,
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
  Input,
  Separator,
} from "@/components/ui";
import { rememberReturnTo, useAuth } from "@/lib/auth-context";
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
  const [emailError, setEmailError] = useState("");
  const [passwordError, setPasswordError] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState<"email" | "Google" | "Apple" | null>(null);
  const [returnTo, setReturnTo] = useState("/overview");

  const socialProviders =
    auth.socialProviders.length > 0
      ? auth.socialProviders
      : (["Google", "Apple"] as const);

  useEffect(() => {
    const next = new URLSearchParams(location.search).get("returnTo") ?? "/overview";
    setReturnTo(next);
    rememberReturnTo(next);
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
      await auth.signIn(normalizeEmail(email), password, returnTo);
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
      await auth.socialSignIn(provider, returnTo);
    } catch (e) {
      setError(authErrorMessage(e));
    } finally {
      setPending(null);
    }
  }

  const busy = pending !== null;

  return (
    <main className="relative min-h-svh bg-background lg:grid lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <AuthBrandPanel />

      <section className="relative flex min-h-svh flex-col bg-background">
        <div className="absolute right-4 top-4 z-20 sm:right-6 sm:top-6">
          <ThemeMenu />
        </div>

        <div className="flex flex-1 flex-col justify-center px-5 py-10 sm:px-6 lg:px-10">
          <div className="mx-auto mb-8 flex w-full max-w-[440px] items-center gap-3 lg:hidden">
            <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-card">
              <Building2 className="h-5 w-5" strokeWidth={1.75} aria-hidden />
            </span>
            <div>
              <p className="text-sm font-semibold tracking-tight text-foreground">
                Ateno Business
              </p>
              <p className="text-xs text-muted-foreground">Для партнёров</p>
            </div>
          </div>

          <Card className="mx-auto w-full max-w-[440px] border-border bg-card p-6 shadow-sm sm:p-8">
            <CardHeader className="gap-4">
              <div className="hidden items-center gap-3 lg:flex">
                <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-background">
                  <Building2 className="h-5 w-5" strokeWidth={1.75} aria-hidden />
                </span>
                <div className="min-w-0">
                  <div className="flex flex-wrap items-center gap-2">
                    <p className="text-sm font-semibold tracking-tight text-foreground">
                      Ateno Business
                    </p>
                    <Badge>Для партнёров</Badge>
                  </div>
                </div>
              </div>

              <div className="space-y-2">
                <CardTitle>С возвращением</CardTitle>
                <CardDescription>
                  Войдите, чтобы управлять своим бизнесом в Ateno.
                </CardDescription>
              </div>
            </CardHeader>

            <CardContent>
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
            </CardContent>

            <CardFooter>
              <Separator />
              <p className="text-center text-sm text-muted-foreground">
                Нет аккаунта?{" "}
                <Link
                  href="/sign-up"
                  className="font-semibold text-foreground underline-offset-4 transition-colors duration-150 hover:underline"
                >
                  Создать аккаунт
                </Link>
              </p>
              <p className="text-center text-xs leading-relaxed text-muted-foreground">
                Продолжая, вы соглашаетесь с{" "}
                <Link
                  href="/sign-in"
                  className="underline underline-offset-2 hover:text-foreground"
                >
                  условиями использования
                </Link>{" "}
                и{" "}
                <Link
                  href="/sign-in"
                  className="underline underline-offset-2 hover:text-foreground"
                >
                  политикой конфиденциальности
                </Link>
                .
              </p>
            </CardFooter>
          </Card>
        </div>
      </section>
    </main>
  );
}
