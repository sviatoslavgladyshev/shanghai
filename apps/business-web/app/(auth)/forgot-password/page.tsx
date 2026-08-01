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
  Input,
  Separator,
} from "@/components/ui";
import { pendingAuthEmail, rememberAuthEmail, useAuth } from "@/lib/auth-context";
import {
  authErrorMessageLocalized,
  normalizeEmail,
  validEmail,
} from "@/lib/auth-utils";
import { useT } from "@/lib/i18n";

export default function ForgotPasswordPage() {
  const t = useT();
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
    if (!validEmail(email)) return setError(t("auth.signInPage.emailInvalid"));
    setPending(true);
    setError("");
    try {
      await auth.beginPasswordReset(normalizeEmail(email));
    } catch (caught) {
      setError(authErrorMessageLocalized(caught, t));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title={t("auth.forgotPasswordPage.title")}
      description={t("auth.forgotPasswordPage.description")}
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
            <FormLabel htmlFor="email">{t("auth.email")}</FormLabel>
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
          {pending ? t("auth.forgotPasswordPage.sending") : t("auth.forgotPasswordPage.getCode")}
        </Button>
      </Form>
    </AuthCard>
  );
}
