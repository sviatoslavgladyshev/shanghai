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
  authErrorMessageLocalized,
  normalizeEmail,
  passwordValidationKey,
  validEmail,
} from "@/lib/auth-utils";
import { useT } from "@/lib/i18n";

export default function SignUpPage() {
  const t = useT();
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
    if (!validEmail(email)) return setError(t("auth.signInPage.emailInvalid"));
    const passwordKey = passwordValidationKey(password);
    if (passwordKey) return setError(t(passwordKey));
    if (password !== confirm) return setError(t("auth.passwordField.mismatch"));
    setPending(true);
    try {
      await auth.signUp(normalizeEmail(email), password);
    } catch (caught) {
      setError(authErrorMessageLocalized(caught, t));
    } finally {
      setPending(false);
    }
  }

  return (
    <AuthCard
      title={t("auth.signUpPage.title")}
      description={t("auth.signUpPage.description")}
      footer={
        <>
          <Separator />
          <p className="text-center text-sm text-muted-foreground">
            {t("auth.signUpPage.alreadyHaveAccount")}{" "}
            <AuthBackLink href="/sign-in" className="align-middle">
              {t("auth.signIn")}
            </AuthBackLink>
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
        <FormField>
          <FormItem>
            <FormLabel htmlFor="password">{t("auth.password")}</FormLabel>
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
              {t("auth.passwordField.hint")}
            </p>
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
        <Button type="submit" disabled={pending}>
          {pending ? t("auth.signUpPage.creating") : t("auth.signUpPage.createAccount")}
        </Button>
      </Form>
    </AuthCard>
  );
}
