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
import { authErrorMessageLocalized } from "@/lib/auth-utils";
import { useT } from "@/lib/i18n";

export default function VerifyEmailPage() {
  const t = useT();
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
      setError(direct ? caught.message : authErrorMessageLocalized(caught, t));
      setPending(false);
    }
  }

  async function resend() {
    setError("");
    try {
      await auth.resendConfirmationCode();
      setCooldown(60);
    } catch (caught) {
      setError(authErrorMessageLocalized(caught, t));
    }
  }

  const status =
    auth.confirmationStage === "signing-in"
      ? t("auth.verifyEmailPage.signingIn")
      : auth.confirmationStage === "loading-workspace"
        ? t("auth.verifyEmailPage.loadingWorkspace")
        : pending
          ? t("auth.verifyEmailPage.verifying")
          : t("auth.verifyEmailPage.confirm");

  return (
    <AuthCard
      title={t("auth.verifyEmailPage.title")}
      description={t("auth.verifyEmailPage.description", {
        email: email || t("auth.verifyEmailPage.emailFallback"),
      })}
      footer={
        <>
          <Separator />
          <p className="text-center">
            <AuthBackLink href="/sign-in">{t("auth.backToSignIn")}</AuthBackLink>
          </p>
        </>
      }
    >
      <Form onSubmit={submit} className="gap-4">
        {error ? <Alert>{error}</Alert> : null}
        <FormField>
          <FormItem>
            <FormLabel htmlFor="code">{t("auth.verifyEmailPage.confirmationCode")}</FormLabel>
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
          {cooldown
            ? t("auth.verifyEmailPage.resendIn", { seconds: cooldown })
            : t("auth.verifyEmailPage.resendCode")}
        </Button>
      </Form>
    </AuthCard>
  );
}
