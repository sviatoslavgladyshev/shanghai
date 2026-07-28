"use client";

import { FormEvent, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { Building2 } from "lucide-react";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { COMMON_TIMEZONES } from "@/lib/format-business";
import { useT } from "@/lib/i18n";

type RequiredStepId =
  | "name"
  | "category"
  | "countryRegion"
  | "city"
  | "contactEmail"
  | "timezone";

type Draft = {
  name: string;
  category: string;
  countryRegion: string;
  city: string;
  contactEmail: string;
  timezone: string;
};

const STEPS: RequiredStepId[] = [
  "name",
  "category",
  "countryRegion",
  "city",
  "contactEmail",
  "timezone",
];

const emptyDraft: Draft = {
  name: "",
  category: "",
  countryRegion: "China",
  city: "",
  contactEmail: "",
  timezone: "Asia/Shanghai",
};

export default function BusinessOnboarding() {
  const t = useT();
  const router = useRouter();
  const business = useBusiness();
  const [stepIndex, setStepIndex] = useState(0);
  const [draft, setDraft] = useState<Draft>(emptyDraft);
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);

  const stepId = STEPS[stepIndex]!;
  const total = STEPS.length;
  const isLast = stepIndex === total - 1;

  const copy = useMemo(() => {
    switch (stepId) {
      case "name":
        return {
          title: t("onboarding.nameTitle"),
          hint: t("onboarding.nameHint"),
          label: t("onboarding.nameLabel"),
        };
      case "category":
        return {
          title: t("onboarding.categoryTitle"),
          hint: t("onboarding.categoryHint"),
          label: t("onboarding.categoryLabel"),
          placeholder: t("onboarding.categoryPlaceholder"),
        };
      case "countryRegion":
        return {
          title: t("onboarding.countryTitle"),
          hint: t("onboarding.countryHint"),
          label: t("onboarding.countryLabel"),
        };
      case "city":
        return {
          title: t("onboarding.cityTitle"),
          hint: t("onboarding.cityHint"),
          label: t("onboarding.cityLabel"),
        };
      case "contactEmail":
        return {
          title: t("onboarding.emailTitle"),
          hint: t("onboarding.emailHint"),
          label: t("onboarding.emailLabel"),
        };
      case "timezone":
        return {
          title: t("onboarding.timezoneTitle"),
          hint: t("onboarding.timezoneHint"),
          label: t("onboarding.timezoneLabel"),
        };
    }
  }, [stepId, t]);

  function updateField(value: string) {
    setDraft((current) => ({ ...current, [stepId]: value }));
    setError("");
  }

  async function completeAndStartTrial(nextDraft: Draft) {
    setSaving(true);
    setError("");
    try {
      const result = await apiFetch<{ business: { id: string } }>("/businesses", {
        method: "POST",
        body: JSON.stringify({
          name: nextDraft.name.trim(),
          category: nextDraft.category.trim(),
          countryRegion: nextDraft.countryRegion.trim(),
          city: nextDraft.city.trim(),
          contactEmail: nextDraft.contactEmail.trim(),
          timezone: nextDraft.timezone.trim(),
        }),
      });
      const businessId = result.business.id;
      localStorage.setItem("ateno.lastBusinessId", businessId);
      await business.refreshBusinesses();
      await business.selectBusiness(businessId);
      await apiFetch(`/businesses/${businessId}/trial/start`, {
        method: "POST",
        body: JSON.stringify({}),
      });
      router.replace("/overview");
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setSaving(false);
    }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const value = draft[stepId].trim();
    if (!value) {
      setError(t("common.required"));
      return;
    }
    if (stepId === "name" && value.length < 2) {
      setError(t("common.required"));
      return;
    }
    if (stepId === "contactEmail" && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
      setError(t("common.required"));
      return;
    }

    const nextDraft = { ...draft, [stepId]: value };
    setDraft(nextDraft);

    if (!isLast) {
      setStepIndex((index) => index + 1);
      return;
    }

    await completeAndStartTrial(nextDraft);
  }

  const progress = Math.round(((stepIndex + 1) / total) * 100);

  return (
    <main className="flex min-h-svh items-start justify-center bg-muted/20 px-4 py-10 sm:px-6">
      <Card className="w-full max-w-xl rounded-2xl border-border p-5 shadow-sm sm:p-7">
        <div className="mb-6 flex items-start gap-3">
          <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-muted">
            <Building2 className="h-4 w-4 text-muted-foreground" aria-hidden />
          </span>
          <div className="min-w-0 flex-1">
            <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
              {t("onboarding.eyebrow")}
            </p>
            <p className="m-0 mt-1 text-sm text-muted-foreground">
              {t("onboarding.progress", {
                current: stepIndex + 1,
                total,
              })}
            </p>
            <div className="mt-3 h-2 overflow-hidden rounded-full bg-muted">
              <div
                className="h-full rounded-full bg-primary transition-all"
                style={{ width: `${progress}%` }}
              />
            </div>
          </div>
        </div>

        <form className="grid gap-5" onSubmit={(event) => void submit(event)}>
          <div>
            <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground">
              {copy.title}
            </h1>
            <p className="mt-2 text-sm text-muted-foreground">{copy.hint}</p>
          </div>

          <div className="grid gap-2">
            <Label htmlFor={stepId}>{copy.label}</Label>
            {stepId === "timezone" ? (
              <select
                id={stepId}
                value={draft.timezone}
                onChange={(event) => updateField(event.target.value)}
                required
                className="auth-input flex h-12 w-full rounded-xl border border-border bg-background px-3 text-sm"
                disabled={saving}
              >
                {COMMON_TIMEZONES.map((zone) => (
                  <option key={zone.value} value={zone.value}>
                    {zone.label}
                  </option>
                ))}
              </select>
            ) : (
              <Input
                id={stepId}
                type={stepId === "contactEmail" ? "email" : "text"}
                value={draft[stepId]}
                onChange={(event) => updateField(event.target.value)}
                required
                minLength={stepId === "name" ? 2 : undefined}
                placeholder={"placeholder" in copy ? copy.placeholder : undefined}
                className="h-12 rounded-xl"
                autoFocus
                disabled={saving}
              />
            )}
          </div>

          {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}

          <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between">
            <Button
              type="button"
              variant="outline"
              className="h-11 w-full sm:w-auto"
              disabled={saving || stepIndex === 0}
              onClick={() => {
                setError("");
                setStepIndex((index) => Math.max(0, index - 1));
              }}
            >
              {t("common.back")}
            </Button>
            <Button type="submit" className="h-11 w-full sm:w-auto" disabled={saving}>
              {saving
                ? isLast
                  ? t("onboarding.startingTrial")
                  : t("onboarding.creating")
                : isLast
                  ? t("onboarding.finish")
                  : t("common.next")}
            </Button>
          </div>
        </form>
      </Card>
    </main>
  );
}
