"use client";

import { FormEvent, useEffect, useState } from "react";
import { AuthBackLink } from "@/components/auth/auth-back-link";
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
  Input,
  Separator,
} from "@/components/ui";
import { pendingAuthEmail, rememberAuthEmail, useAuth } from "@/lib/auth-context";
import {
  authErrorMessage,
  normalizeEmail,
  passwordError,
  validEmail,
} from "@/lib/auth-utils";

export default function SignUpPage() {
  const auth = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  useEffect(() => {
    const saved = pendingAuthEmail();
    if (saved) setEmail(saved);
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setError("");
    if (!validEmail(email)) return setError("Введите корректный email.");
    const problem = passwordError(password);
    if (problem) return setError(problem);
    if (password !== confirm) return setError("Пароли не совпадают.");
    setPending(true);
    try {
      await auth.signUp(normalizeEmail(email), password);
    } catch (caught) {
      setError(authErrorMessage(caught));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title="Создать аккаунт"
      description="Зарегистрируйте рабочий аккаунт. Мы отправим код подтверждения на email."
      footer={
        <>
          <Separator />
          <p className="text-center text-sm text-muted-foreground">
            Уже есть аккаунт?{" "}
            <AuthBackLink href="/sign-in" className="align-middle">
              Войти
            </AuthBackLink>
          </p>
        </>
      }
    >
      <Form onSubmit={submit} className="gap-4">
        {error ? <Alert>{error}</Alert> : null}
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
                onChange={(e) => {
                  setEmail(e.target.value);
                  rememberAuthEmail(e.target.value);
                }}
              />
            </FormControl>
          </FormItem>
        </FormField>
        <FormField>
          <FormItem>
            <FormLabel htmlFor="password">Пароль</FormLabel>
            <FormControl>
              <PasswordInput
                id="password"
                autoComplete="new-password"
                required
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
            </FormControl>
            <p className="text-xs leading-relaxed text-muted-foreground">
              Минимум 10 символов, A–Z, a–z и цифра.
            </p>
          </FormItem>
        </FormField>
        <FormField>
          <FormItem>
            <FormLabel htmlFor="confirm">Повторите пароль</FormLabel>
            <FormControl>
              <PasswordInput
                id="confirm"
                autoComplete="new-password"
                required
                value={confirm}
                onChange={(e) => setConfirm(e.target.value)}
              />
            </FormControl>
          </FormItem>
        </FormField>
        <Button type="submit" disabled={pending}>
          {pending ? "Создаём…" : "Создать аккаунт"}
        </Button>
      </Form>
    </AuthCard>
  );
}
