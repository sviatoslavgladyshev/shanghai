"use client";

import Link from "next/link";
import { FormEvent, useEffect, useState } from "react";
import { AuthBackLink } from "@/components/auth/auth-back-link";
import { AuthCard } from "@/components/auth/auth-card";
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
import { authErrorMessage, normalizeEmail, validEmail } from "@/lib/auth-utils";

export default function ForgotPasswordPage() {
  const auth = useAuth();
  const [email, setEmail] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  useEffect(() => {
    const saved = pendingAuthEmail();
    if (saved) setEmail(saved);
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (!validEmail(email)) return setError("Введите корректный email.");
    setPending(true);
    setError("");
    try {
      await auth.beginPasswordReset(normalizeEmail(email));
    } catch (caught) {
      setError(authErrorMessage(caught));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title="Восстановление пароля"
      description="Если аккаунт с этим email существует, мы отправим код для сброса пароля."
      footer={
        <>
          <Separator />
          <p className="text-center">
            <AuthBackLink href="/sign-in">Вернуться ко входу</AuthBackLink>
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
        <Button type="submit" disabled={pending}>
          {pending ? "Отправляем…" : "Получить код"}
        </Button>
      </Form>
    </AuthCard>
  );
}
