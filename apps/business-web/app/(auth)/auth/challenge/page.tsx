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
import {
  authErrorMessageLocalized,
  passwordValidationKey,
} from "@/lib/auth-utils";
import { useT } from "@/lib/i18n";

export default function ChallengePage() {
  const t = useT();
  const auth = useAuth();
  const [kind, setKind] = useState<string | null>(null);
  const [value, setValue] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  useEffect(() => setKind(pendingChallenge()), []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (kind === "new-password") {
      const passwordKey = passwordValidationKey(value);
      if (passwordKey) return setError(t(passwordKey));
    }
    setPending(true);
    setError("");
    try {
      await auth.completeChallenge(value);
    } catch (caught) {
      setError(authErrorMessageLocalized(caught, t));
    } finally {
      setPending(false);
    }
  }

  const password = kind === "new-password";

  return (
    <AuthCard
      title={
        password
          ? t("auth.challengePage.setPasswordTitle")
          : t("auth.challengePage.verificationTitle")
      }
      description={
        password
          ? t("auth.challengePage.setPasswordDescription")
          : t("auth.challengePage.verificationDescription")
      }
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
        {!kind ? (
          <Alert>{t("auth.challengePage.sessionNotFound")}</Alert>
        ) : null}
        {error ? <Alert>{error}</Alert> : null}
        <FormField>
          <FormItem>
            <FormLabel htmlFor="challenge">
              {password
                ? t("auth.passwordField.newPassword")
                : t("auth.challengePage.confirmationCode")}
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
          {pending ? t("auth.challengePage.verifying") : t("auth.challengePage.continue")}
        </Button>
      </Form>
    </AuthCard>
  );
}
