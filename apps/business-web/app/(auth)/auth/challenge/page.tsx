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
  InputOTP,
  Separator,
} from "@/components/ui";
import { pendingChallenge, useAuth } from "@/lib/auth-context";
import { authErrorMessage, passwordError } from "@/lib/auth-utils";

export default function ChallengePage() {
  const auth = useAuth();
  const [kind, setKind] = useState<string | null>(null);
  const [value, setValue] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  useEffect(() => setKind(pendingChallenge()), []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (kind === "new-password") {
      const problem = passwordError(value);
      if (problem) return setError(problem);
    }
    setPending(true);
    setError("");
    try {
      await auth.completeChallenge(value);
    } catch (caught) {
      setError(authErrorMessage(caught));
    } finally {
      setPending(false);
    }
  }

  const password = kind === "new-password";

  return (
    <AuthCard
      title={password ? "Установите новый пароль" : "Дополнительная проверка"}
      description={
        password
          ? "Нужно задать новый пароль, прежде чем продолжить."
          : "Введите код подтверждения из SMS, email или приложения-аутентификатора."
      }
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
        {!kind ? (
          <Alert>Сессия проверки не найдена. Повторите вход.</Alert>
        ) : null}
        {error ? <Alert>{error}</Alert> : null}
        <FormField>
          <FormItem>
            <FormLabel htmlFor="challenge">
              {password ? "Новый пароль" : "Код подтверждения"}
            </FormLabel>
            <FormControl>
              {password ? (
                <PasswordInput
                  id="challenge"
                  autoComplete="new-password"
                  value={value}
                  onChange={(e) => setValue(e.target.value)}
                />
              ) : (
                <InputOTP
                  id="challenge"
                  value={value}
                  onChange={(e) =>
                    setValue(e.target.value.replace(/\D/g, ""))
                  }
                />
              )}
            </FormControl>
          </FormItem>
        </FormField>
        <Button
          type="submit"
          disabled={pending || !kind || (!password && value.length !== 6)}
        >
          {pending ? "Проверяем…" : "Продолжить"}
        </Button>
      </Form>
    </AuthCard>
  );
}
