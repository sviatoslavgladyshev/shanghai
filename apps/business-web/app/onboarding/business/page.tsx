"use client";

import { FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { ArrowLeft, ArrowRight, Building2, Loader2, Sparkles } from "lucide-react";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  BUSINESS_CATEGORY_IDS,
  BUSINESS_CATEGORY_VALUES,
  CHINA_CITY_IDS,
  CHINA_CITY_VALUES,
  DEFAULT_COUNTRY_REGION,
  categoryIdFromValue,
  cityIdFromValue,
  type BusinessCategoryId,
  type ChinaCityId,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";

type RequiredStepId = "name" | "category" | "city" | "contactEmail";

type Draft = {
  name: string;
  category: string;
  countryRegion: string;
  city: string;
  contactEmail: string;
  timezone: string;
};

const STEPS: RequiredStepId[] = ["name", "category", "city", "contactEmail"];
const DEFAULT_TIMEZONE = "Asia/Shanghai";

const emptyDraft: Draft = {
  name: "",
  category: "",
  countryRegion: DEFAULT_COUNTRY_REGION,
  city: "",
  contactEmail: "",
  timezone: DEFAULT_TIMEZONE,
};

const DRAFT_STORAGE_KEY = "ateno.businessOnboarding.draft.v3";
const selectClassName =
  "auth-input flex h-12 w-full rounded-xl border border-border bg-background px-3 text-sm";

function isStepId(value: string | null): value is RequiredStepId {
  return value != null && (STEPS as string[]).includes(value);
}

function stepIndexFromParam(raw: string | null): number {
  // Legacy bookmarks from removed steps.
  if (raw === "countryRegion") return STEPS.indexOf("city");
  if (raw === "timezone") return STEPS.indexOf("contactEmail");
  if (!isStepId(raw)) return 0;
  return STEPS.indexOf(raw);
}

function readStoredDraft(): Draft {
  if (typeof window === "undefined") return emptyDraft;
  try {
    const raw =
      sessionStorage.getItem(DRAFT_STORAGE_KEY) ??
      sessionStorage.getItem("ateno.businessOnboarding.draft.v2") ??
      sessionStorage.getItem("ateno.businessOnboarding.draft");
    if (!raw) return emptyDraft;
    const parsed = JSON.parse(raw) as Partial<Draft>;
    const categoryRaw =
      typeof parsed.category === "string" ? parsed.category : "";
    const cityRaw = typeof parsed.city === "string" ? parsed.city : "";
    const categoryId = categoryIdFromValue(categoryRaw);
    const cityId = cityIdFromValue(cityRaw);
    return {
      name: typeof parsed.name === "string" ? parsed.name : emptyDraft.name,
      category: categoryId ? BUSINESS_CATEGORY_VALUES[categoryId] : "",
      countryRegion: DEFAULT_COUNTRY_REGION,
      city: cityId ? CHINA_CITY_VALUES[cityId] : "",
      contactEmail:
        typeof parsed.contactEmail === "string"
          ? parsed.contactEmail
          : emptyDraft.contactEmail,
      timezone: DEFAULT_TIMEZONE,
    };
  } catch {
    return emptyDraft;
  }
}

function writeStoredDraft(draft: Draft) {
  if (typeof window === "undefined") return;
  sessionStorage.setItem(
    DRAFT_STORAGE_KEY,
    JSON.stringify({
      ...draft,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }),
  );
}

function clearStoredDraft() {
  if (typeof window === "undefined") return;
  sessionStorage.removeItem(DRAFT_STORAGE_KEY);
  sessionStorage.removeItem("ateno.businessOnboarding.draft.v2");
  sessionStorage.removeItem("ateno.businessOnboarding.draft");
}

function BusinessOnboardingInner() {
  const t = useT();
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const business = useBusiness();
  const [draft, setDraft] = useState<Draft>(emptyDraft);
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);
  const [hydrated, setHydrated] = useState(false);

  const stepIndex = stepIndexFromParam(searchParams.get("step"));
  const stepId = STEPS[stepIndex]!;
  const total = STEPS.length;
  const isLast = stepIndex === total - 1;

  const selectedCategoryId = categoryIdFromValue(draft.category);
  const selectedCityId = cityIdFromValue(draft.city);

  useEffect(() => {
    setDraft(readStoredDraft());
    setHydrated(true);
  }, []);

  useEffect(() => {
    if (!hydrated) return;
    writeStoredDraft(draft);
  }, [draft, hydrated]);

  // Keep the step in the URL so refresh / share / back-forward restore it.
  useEffect(() => {
    const current = searchParams.get("step");
    if (isStepId(current)) return;
    const params = new URLSearchParams(searchParams.toString());
    if (current === "countryRegion") params.set("step", "city");
    else if (current === "timezone") params.set("step", "contactEmail");
    else params.set("step", STEPS[0]!);
    router.replace(`${pathname}?${params.toString()}`);
  }, [pathname, router, searchParams]);

  function goToStep(index: number) {
    const clamped = Math.max(0, Math.min(total - 1, index));
    const nextStep = STEPS[clamped]!;
    const params = new URLSearchParams(searchParams.toString());
    params.set("step", nextStep);
    setError("");
    router.push(`${pathname}?${params.toString()}`);
  }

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
      case "city":
        return {
          title: t("onboarding.cityTitle"),
          hint: t("onboarding.cityHint"),
          label: t("onboarding.cityLabel"),
          placeholder: t("onboarding.cityPlaceholder"),
        };
      case "contactEmail":
        return {
          title: t("onboarding.emailTitle"),
          hint: t("onboarding.emailHint"),
          label: t("onboarding.emailLabel"),
        };
    }
  }, [stepId, t]);

  function updateField(value: string) {
    setDraft((current) => ({
      ...current,
      [stepId]: value,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }));
    setError("");
  }

  function updateCategory(id: BusinessCategoryId | "") {
    setDraft((current) => ({
      ...current,
      category: id ? BUSINESS_CATEGORY_VALUES[id] : "",
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }));
    setError("");
  }

  function updateCity(id: ChinaCityId | "") {
    setDraft((current) => ({
      ...current,
      city: id ? CHINA_CITY_VALUES[id] : "",
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }));
    setError("");
  }

  async function completeOnboarding(nextDraft: Draft) {
    setSaving(true);
    setError("");
    try {
      const result = await apiFetch<{ business: { id: string } }>("/businesses", {
        method: "POST",
        body: JSON.stringify({
          name: nextDraft.name.trim(),
          category: nextDraft.category.trim(),
          countryRegion: DEFAULT_COUNTRY_REGION,
          city: nextDraft.city.trim(),
          contactEmail: nextDraft.contactEmail.trim(),
          timezone: DEFAULT_TIMEZONE,
        }),
      });
      const businessId = result.business.id;
      localStorage.setItem("ateno.lastBusinessId", businessId);
      clearStoredDraft();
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
    if (stepId === "category" && !categoryIdFromValue(value)) {
      setError(t("common.required"));
      return;
    }
    if (stepId === "city" && !cityIdFromValue(value)) {
      setError(t("common.required"));
      return;
    }
    if (stepId === "contactEmail" && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
      setError(t("common.required"));
      return;
    }

    const nextDraft = {
      ...draft,
      [stepId]: value,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    };
    setDraft(nextDraft);

    if (!isLast) {
      goToStep(stepIndex + 1);
      return;
    }

    await completeOnboarding(nextDraft);
  }

  const progress = Math.round(((stepIndex + 1) / total) * 100);
  const year = new Date().getFullYear();

  return (
    <main className="flex min-h-svh flex-col bg-background">
      <div className="flex flex-1 items-start justify-center px-4 py-10 sm:px-6">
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
              {stepId === "category" ? (
                <select
                  id={stepId}
                  value={selectedCategoryId ?? ""}
                  onChange={(event) =>
                    updateCategory((event.target.value || "") as BusinessCategoryId | "")
                  }
                  required
                  className={selectClassName}
                  disabled={saving}
                >
                  <option value="">{copy.placeholder}</option>
                  {BUSINESS_CATEGORY_IDS.map((id) => (
                    <option key={id} value={id}>
                      {t(`onboarding.categories.${id}`)}
                    </option>
                  ))}
                </select>
              ) : stepId === "city" ? (
                <select
                  id={stepId}
                  value={selectedCityId ?? ""}
                  onChange={(event) =>
                    updateCity((event.target.value || "") as ChinaCityId | "")
                  }
                  required
                  className={selectClassName}
                  disabled={saving}
                >
                  <option value="">{copy.placeholder}</option>
                  {CHINA_CITY_IDS.map((id) => (
                    <option key={id} value={id}>
                      {t(`onboarding.cities.${id}`)}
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
                className="h-11 w-full gap-2 sm:w-auto"
                disabled={saving || stepIndex === 0}
                onClick={() => goToStep(stepIndex - 1)}
              >
                <ArrowLeft className="h-4 w-4" aria-hidden />
                {t("common.back")}
              </Button>
              <Button
                type="submit"
                className="h-11 w-full gap-2 sm:w-auto"
                disabled={saving}
              >
                {saving ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
                    {isLast
                      ? t("onboarding.startingTrial")
                      : t("onboarding.creating")}
                  </>
                ) : isLast ? (
                  <>
                    <Sparkles className="h-4 w-4" aria-hidden />
                    {t("onboarding.finish")}
                  </>
                ) : (
                  <>
                    {t("common.next")}
                    <ArrowRight className="h-4 w-4" aria-hidden />
                  </>
                )}
              </Button>
            </div>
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

export default function BusinessOnboarding() {
  return (
    <Suspense
      fallback={
        <main className="flex min-h-svh items-center justify-center bg-background">
          <p className="m-0 text-sm text-muted-foreground">…</p>
        </main>
      }
    >
      <BusinessOnboardingInner />
    </Suspense>
  );
}
