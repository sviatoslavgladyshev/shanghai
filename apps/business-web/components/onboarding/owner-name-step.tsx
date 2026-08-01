"use client";

import { FormEvent, useEffect, useState } from "react";
import { ArrowRight, Loader2 } from "lucide-react";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useT } from "@/lib/i18n";

const OWNER_NAME_DRAFT_KEY = "ateno.ownerNameDraft.v1";

type OwnerNameDraft = { firstName: string; lastName: string };

function readOwnerNameDraft(): OwnerNameDraft | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = localStorage.getItem(OWNER_NAME_DRAFT_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<OwnerNameDraft>;
    return {
      firstName: typeof parsed.firstName === "string" ? parsed.firstName : "",
      lastName: typeof parsed.lastName === "string" ? parsed.lastName : "",
    };
  } catch {
    return null;
  }
}

function writeOwnerNameDraft(draft: OwnerNameDraft) {
  if (typeof window === "undefined") return;
  localStorage.setItem(OWNER_NAME_DRAFT_KEY, JSON.stringify(draft));
}

function clearOwnerNameDraft() {
  if (typeof window === "undefined") return;
  localStorage.removeItem(OWNER_NAME_DRAFT_KEY);
}

export function OwnerNameStep({
  initialFirstName = "",
  initialLastName = "",
  onSaved,
}: {
  initialFirstName?: string;
  initialLastName?: string;
  onSaved: (displayName: string) => void;
}) {
  const t = useT();
  const [firstName, setFirstName] = useState(initialFirstName.trim());
  const [lastName, setLastName] = useState(initialLastName.trim());
  const [draftReady, setDraftReady] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const year = new Date().getFullYear();

  useEffect(() => {
    const draft = readOwnerNameDraft();
    if (draft && (draft.firstName || draft.lastName)) {
      if (draft.firstName) setFirstName(draft.firstName);
      if (draft.lastName) setLastName(draft.lastName);
    }
    setDraftReady(true);
  }, []);

  useEffect(() => {
    if (!draftReady) return;
    writeOwnerNameDraft({ firstName, lastName });
  }, [draftReady, firstName, lastName]);

  async function submit(event: FormEvent) {
    event.preventDefault();
    const displayName = firstName.trim();
    const familyName = lastName.trim();
    if (!displayName || !familyName) return;
    setSaving(true);
    setError(null);
    try {
      await apiFetch("/me", {
        method: "PATCH",
        body: JSON.stringify({ displayName, lastName: familyName }),
      });
      clearOwnerNameDraft();
      onSaved(displayName);
    } catch (err) {
      setError(err instanceof Error ? err.message : t("onboarding.import.error"));
    } finally {
      setSaving(false);
    }
  }

  const canSubmit = Boolean(firstName.trim() && lastName.trim());

  return (
    <main className="flex min-h-svh flex-col bg-background">
      <div className="flex flex-1 items-start justify-center px-4 py-10 sm:px-6">
        <Card className="w-full max-w-xl p-5 sm:p-7">
          <form className="grid gap-5" onSubmit={submit}>
            <div>
              <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
                {t("onboarding.eyebrow")}
              </p>
              <h1 className="mt-2 text-2xl font-semibold">{t("onboarding.ownerNameTitle")}</h1>
              <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.ownerNameHint")}</p>
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              <div className="grid gap-2">
                <Label htmlFor="owner-first-name">{t("onboarding.ownerFirstNameLabel")}</Label>
                <Input
                  id="owner-first-name"
                  autoComplete="given-name"
                  autoFocus
                  required
                  maxLength={100}
                  value={firstName}
                  onChange={(event) => setFirstName(event.target.value)}
                  disabled={saving}
                />
              </div>
              <div className="grid gap-2">
                <Label htmlFor="owner-last-name">{t("onboarding.ownerLastNameLabel")}</Label>
                <Input
                  id="owner-last-name"
                  autoComplete="family-name"
                  required
                  maxLength={100}
                  value={lastName}
                  onChange={(event) => setLastName(event.target.value)}
                  disabled={saving}
                />
              </div>
            </div>
            {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
            <Button type="submit" disabled={saving || !canSubmit} className="w-full sm:w-auto">
              {saving ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
                  {t("onboarding.ownerNameSaving")}
                </>
              ) : (
                <>
                  {t("onboarding.ownerNameContinue")}
                  <ArrowRight className="h-4 w-4" aria-hidden />
                </>
              )}
            </Button>
          </form>
        </Card>
      </div>

      <footer className="shrink-0 px-4 pb-6 pt-2 text-center sm:px-6">
        <p className="m-0 text-xs text-muted-foreground">
          {t("onboarding.footer", { year })}
        </p>
      </footer>
    </main>
  );
}
