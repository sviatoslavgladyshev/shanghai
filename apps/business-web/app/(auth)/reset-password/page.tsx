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
import {
  authErrorMessageLocalized,
  passwordValidationKey,
} from "@/lib/auth-utils";
import { useT } from "@/lib/i18n";

export default function ResetPasswordPage() {
  const t = useT();
  const auth = useAuth();
  const [code, setCode] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    const passwordKey = passwordValidationKey(password);
    if (passwordKey) return setError(t(passwordKey));
    if (password !== confirm) return setError(t("auth.passwordField.mismatch"));
    setPending(true);
    setError("");
    try {
      await auth.confirmPasswordReset(code, password);
    } catch (caught) {
      setError(authErrorMessageLocalized(caught, t));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title={t("auth.resetPasswordPage.title")}
      description={t("auth.resetPasswordPage.description")}
      footer={
        <>
          <Separator />
          <div className="flex flex-col items-center gap-2">
            <AuthBackLink href="/forgot-password">
              {t("auth.resetPasswordPage.requestCodeAgain")}
            </AuthBackLink>
            <AuthBackLink href="/sign-in">{t("auth.backToSignIn")}</AuthBackLink>
          </div>
        </>
      }
    >
      <Form onSubmit={submit} className="gap-4">
        {error ? <Alert>{error}</Alert> : null}
        <FormField>
          <FormItem>
            <FormLabel htmlFor="code">{t("auth.code")}</FormLabel>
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
            <FormLabel htmlFor="password">{t("auth.passwordField.newPassword")}</FormLabel>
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
            <FormLabel htmlFor="confirm">{t("auth.passwordField.confirmPassword")}</FormLabel>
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
          {pending ? t("auth.resetPasswordPage.saving") : t("auth.resetPasswordPage.savePassword")}
        </Button>
      </Form>
    </AuthCard>
  );
}
