"use client";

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
  InputOTP,
  Separator,
} from "@/components/ui";
import { pendingAuthEmail, useAuth } from "@/lib/auth-context";
import { authErrorMessage } from "@/lib/auth-utils";

export default function VerifyEmailPage() {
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
      const direct =
        caught instanceof Error &&
        (caught.message.startsWith("Автоматический") ||
          caught.message.startsWith("Для входа") ||
          caught.message.startsWith("Не удалось"));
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

  const status =
    auth.confirmationStage === "signing-in"
      ? "Входим в аккаунт…"
      : auth.confirmationStage === "loading-workspace"
        ? "Загружаем рабочее пространство…"
        : pending
          ? "Проверяем код…"
          : "Подтвердить";

  return (
    <AuthCard
      title="Подтвердите email"
      description={`Введите шестизначный код, отправленный на ${email || "ваш email"}.`}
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
            <FormLabel htmlFor="code">Код подтверждения</FormLabel>
            <FormControl>
              <InputOTP
                id="code"
                value={code}
                disabled={pending}
                onChange={(event) =>
                  setCode(event.target.value.replace(/\D/g, ""))
                }
                required
              />
            </FormControl>
          </FormItem>
        </FormField>
        <Button type="submit" disabled={pending || code.length !== 6}>
          {status}
        </Button>
        <Button
          type="button"
          variant="secondary"
          disabled={pending || cooldown > 0}
          onClick={() => void resend()}
        >
          {cooldown ? `Повторно через ${cooldown}с` : "Отправить новый код"}
        </Button>
      </Form>
    </AuthCard>
  );
}
