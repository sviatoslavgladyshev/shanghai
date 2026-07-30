"use client";

import { FormEvent, useState } from "react";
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
  InputOTP,
  Separator,
} from "@/components/ui";
import { useAuth } from "@/lib/auth-context";
import { authErrorMessage, passwordError } from "@/lib/auth-utils";

export default function ResetPasswordPage() {
  const auth = useAuth();
  const [code, setCode] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    const problem = passwordError(password);
    if (problem) return setError(problem);
    if (password !== confirm) return setError("Пароли не совпадают.");
    setPending(true);
    setError("");
    try {
      await auth.confirmPasswordReset(code, password);
    } catch (caught) {
      setError(authErrorMessage(caught));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title="Новый пароль"
      description="Введите код из письма и установите новый пароль."
      footer={
        <>
          <Separator />
          <div className="flex flex-col items-center gap-2">
            <AuthBackLink href="/forgot-password">Запросить код снова</AuthBackLink>
            <AuthBackLink href="/sign-in">Вернуться ко входу</AuthBackLink>
          </div>
        </>
      }
    >
      <Form onSubmit={submit} className="gap-4">
        {error ? <Alert>{error}</Alert> : null}
        <FormField>
          <FormItem>
            <FormLabel htmlFor="code">Код</FormLabel>
            <FormControl>
              <InputOTP
                id="code"
                value={code}
                onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
                required
              />
            </FormControl>
          </FormItem>
        </FormField>
        <FormField>
          <FormItem>
            <FormLabel htmlFor="password">Новый пароль</FormLabel>
            <FormControl>
              <PasswordInput
                id="password"
                autoComplete="new-password"
                required
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
            </FormControl>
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
        <Button type="submit" disabled={pending || code.length !== 6}>
          {pending ? "Сохраняем…" : "Сохранить пароль"}
        </Button>
      </Form>
    </AuthCard>
  );
}
