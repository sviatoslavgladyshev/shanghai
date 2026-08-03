"use client";

import { FormEvent, Suspense, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { ArrowLeft, ArrowRight, Building2, ChevronDown, FilePenLine, History, Loader2, MapPin, Sparkles } from "lucide-react";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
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
import { cn } from "@/lib/utils";
import { AmapBusinessImport } from "@/components/onboarding/amap-import/amap-business-import";
import type { MapSearchResult } from "@/components/onboarding/amap-import/types";
import { ManualAddressAmapField } from "@/components/onboarding/manual-address-amap-suggestions";
import { ManualNameAmapSuggestions } from "@/components/onboarding/manual-name-amap-suggestions";
import {
  formatContactEmail,
  formatTelegramHandle,
  formatWechatId,
  PhoneCountryInput,
} from "@/components/onboarding/phone-country-input";
import { OnboardingQuietShell } from "@/components/onboarding/onboarding-quiet-shell";
import { needsOwnerPersonName } from "@/lib/display-name";

type RequiredStepId = "name" | "category" | "city" | "contact";

type Draft = {
  name: string;
  category: string;
  countryRegion: string;
  city: string;
  address: string;
  phone: string;
  wechatId: string;
  telegramHandle: string;
  whatsappNumber: string;
  contactEmail: string;
  timezone: string;
};

const STEPS: RequiredStepId[] = ["name", "category", "city", "contact"];
const DEFAULT_TIMEZONE = "Asia/Shanghai";

const emptyDraft: Draft = {
  name: "",
  category: "",
  countryRegion: DEFAULT_COUNTRY_REGION,
  city: "",
  address: "",
  phone: "",
  wechatId: "",
  telegramHandle: "",
  whatsappNumber: "",
  contactEmail: "",
  timezone: DEFAULT_TIMEZONE,
};

const DRAFT_STORAGE_KEY = "ateno.businessOnboarding.draft.v5";
const LEGACY_DRAFT_KEYS = [
  "ateno.businessOnboarding.draft.v4",
  "ateno.businessOnboarding.draft.v3",
  "ateno.businessOnboarding.draft.v2",
  "ateno.businessOnboarding.draft",
] as const;
const selectClassName =
  "auth-input flex h-12 w-full appearance-none rounded-xl border border-border bg-background px-3 pr-11 text-sm";

function SelectField({
  id,
  value,
  onChange,
  disabled,
  children,
}: {
  id: string;
  value: string;
  onChange: (value: string) => void;
  disabled?: boolean;
  children: ReactNode;
}) {
  return (
    <div className="relative">
      <select
        id={id}
        value={value}
        onChange={(event) => onChange(event.target.value)}
        required
        className={selectClassName}
        disabled={disabled}
      >
        {children}
      </select>
      <ChevronDown
        className="pointer-events-none absolute right-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
        strokeWidth={2}
        aria-hidden
      />
    </div>
  );
}

function isStepId(value: string | null): value is RequiredStepId {
  return value != null && (STEPS as string[]).includes(value);
}

function stepIndexFromParam(raw: string | null): number {
  // Legacy bookmarks from removed / renamed steps.
  if (raw === "countryRegion") return STEPS.indexOf("city");
  if (raw === "timezone" || raw === "contactEmail") return STEPS.indexOf("contact");
  if (!isStepId(raw)) return 0;
  return STEPS.indexOf(raw);
}

function readStorageItem(key: string): string | null {
  if (typeof window === "undefined") return null;
  try {
    return localStorage.getItem(key) ?? sessionStorage.getItem(key);
  } catch {
    return null;
  }
}

function parseDraft(raw: string): Draft {
  const parsed = JSON.parse(raw) as Partial<Draft> & {
    categoryId?: string;
    cityId?: string;
  };
  const categoryRaw =
    (typeof parsed.categoryId === "string" && parsed.categoryId) ||
    (typeof parsed.category === "string" ? parsed.category : "");
  const cityRaw =
    (typeof parsed.cityId === "string" && parsed.cityId) ||
    (typeof parsed.city === "string" ? parsed.city : "");
  const categoryId = categoryIdFromValue(categoryRaw);
  const cityId = cityIdFromValue(cityRaw);
  return {
    name: typeof parsed.name === "string" ? parsed.name : emptyDraft.name,
    category: categoryId ? BUSINESS_CATEGORY_VALUES[categoryId] : "",
    countryRegion: DEFAULT_COUNTRY_REGION,
    city: cityId ? CHINA_CITY_VALUES[cityId] : "",
    address: typeof parsed.address === "string" ? parsed.address : "",
    phone: typeof parsed.phone === "string" ? parsed.phone : "",
    wechatId: typeof parsed.wechatId === "string" ? parsed.wechatId : "",
    telegramHandle:
      typeof parsed.telegramHandle === "string" ? parsed.telegramHandle : "",
    whatsappNumber:
      typeof parsed.whatsappNumber === "string" ? parsed.whatsappNumber : "",
    contactEmail:
      typeof parsed.contactEmail === "string"
        ? parsed.contactEmail
        : emptyDraft.contactEmail,
    timezone: DEFAULT_TIMEZONE,
  };
}

function readStoredDraft(): Draft {
  if (typeof window === "undefined") return emptyDraft;
  try {
    const raw =
      readStorageItem(DRAFT_STORAGE_KEY) ??
      LEGACY_DRAFT_KEYS.map(readStorageItem).find(Boolean) ??
      null;
    if (!raw) return emptyDraft;
    return parseDraft(raw);
  } catch {
    return emptyDraft;
  }
}

function writeStoredDraft(draft: Draft) {
  if (typeof window === "undefined") return;
  const categoryId = categoryIdFromValue(draft.category);
  const cityId = cityIdFromValue(draft.city);
  const payload = JSON.stringify({
    name: draft.name,
    category: draft.category,
    categoryId: categoryId ?? "",
    countryRegion: DEFAULT_COUNTRY_REGION,
    city: draft.city,
    cityId: cityId ?? "",
    address: draft.address,
    phone: draft.phone,
    wechatId: draft.wechatId,
    telegramHandle: draft.telegramHandle,
    whatsappNumber: draft.whatsappNumber,
    contactEmail: draft.contactEmail,
    timezone: DEFAULT_TIMEZONE,
  });
  try {
    localStorage.setItem(DRAFT_STORAGE_KEY, payload);
  } catch {
    /* ignore quota / private mode */
  }
}

function clearStoredDraft() {
  if (typeof window === "undefined") return;
  for (const key of [DRAFT_STORAGE_KEY, ...LEGACY_DRAFT_KEYS]) {
    try {
      localStorage.removeItem(key);
      sessionStorage.removeItem(key);
    } catch {
      /* ignore */
    }
  }
}

function ManualBusinessOnboarding({
  onBackToChooser,
  onUseMapSuggestion,
}: {
  onBackToChooser?: () => void;
  onUseMapSuggestion?: (result: MapSearchResult) => void;
}) {
  const t = useT();
  const auth = useAuth();
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const business = useBusiness();
  const [draft, setDraft] = useState<Draft>(emptyDraft);
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);
  const [hydrated, setHydrated] = useState(false);
  const [stepDirection, setStepDirection] = useState<"forward" | "back">(
    "forward",
  );
  const [stepIndex, setStepIndex] = useState(() =>
    stepIndexFromParam(searchParams.get("step")),
  );
  const stepIndexRef = useRef(stepIndex);

  const stepId = STEPS[stepIndex]!;
  const total = STEPS.length;
  const isLast = stepIndex === total - 1;

  useEffect(() => {
    stepIndexRef.current = stepIndex;
  }, [stepIndex]);

  // Browser back/forward — URL is updated via history API in goToStep.
  useEffect(() => {
    function onPopState() {
      const params = new URLSearchParams(window.location.search);
      const next = stepIndexFromParam(params.get("step"));
      const current = stepIndexRef.current;
      if (next === current) return;
      setStepDirection(next > current ? "forward" : "back");
      setStepIndex(next);
      setError("");
    }
    window.addEventListener("popstate", onPopState);
    return () => window.removeEventListener("popstate", onPopState);
  }, []);

  const selectedCategoryId = categoryIdFromValue(draft.category);
  const selectedCityId = cityIdFromValue(draft.city);

  const returnTo = useMemo(() => {
    const params = new URLSearchParams(searchParams.toString());
    params.set("step", STEPS[stepIndex]!);
    return `${pathname}?${params.toString()}`;
  }, [pathname, searchParams, stepIndex]);

  function redirectToSignIn() {
    router.replace(`/sign-in?returnTo=${encodeURIComponent(returnTo)}`);
  }

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(`/sign-in?returnTo=${encodeURIComponent(returnTo)}`);
    }
  }, [auth.isLoading, auth.isAuthenticated, router, returnTo]);

  useEffect(() => {
    setDraft(readStoredDraft());
    // Defer so we never persist the empty SSR draft over a saved one.
    queueMicrotask(() => setHydrated(true));
  }, []);

  useEffect(() => {
    if (!hydrated) return;
    writeStoredDraft(draft);
  }, [draft, hydrated]);

  // Normalize invalid / legacy step query once; step UI is driven by local state.
  useEffect(() => {
    const current = searchParams.get("step");
    if (isStepId(current)) return;
    const params = new URLSearchParams(searchParams.toString());
    let next: RequiredStepId = STEPS[0]!;
    if (current === "countryRegion") next = "city";
    else if (current === "timezone" || current === "contactEmail") next = "contact";
    params.set("step", next);
    setStepIndex(STEPS.indexOf(next));
    window.history.replaceState(null, "", `${pathname}?${params.toString()}`);
  }, [pathname, searchParams]);

  function goToStep(index: number) {
    const clamped = Math.max(0, Math.min(total - 1, index));
    if (clamped === stepIndex) return;
    const nextStep = STEPS[clamped]!;
    const params = new URLSearchParams(window.location.search);
    params.set("step", nextStep);
    setStepDirection(clamped > stepIndex ? "forward" : "back");
    setStepIndex(clamped);
    setError("");
    // Instant URL update — avoid Next soft-nav delay that lags the animation.
    window.history.pushState(null, "", `${pathname}?${params.toString()}`);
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
      case "contact":
        return {
          title: t("onboarding.contactTitle"),
          hint: t("onboarding.contactHint"),
          label: t("onboarding.contactPhoneLabel"),
        };
    }
  }, [stepId, t]);

  function updateField(value: string) {
    if (stepId === "contact") return;
    setDraft((current) => ({
      ...current,
      [stepId]: value,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }));
    setError("");
  }

  function updateContactField(
    key:
      | "phone"
      | "wechatId"
      | "telegramHandle"
      | "whatsappNumber"
      | "contactEmail",
    value: string,
  ) {
    setDraft((current) => ({
      ...current,
      [key]: value,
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

  function updateAddress(value: string) {
    setDraft((current) => ({
      ...current,
      address: value,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    }));
    setError("");
  }

  async function completeOnboarding(nextDraft: Draft) {
    setSaving(true);
    setError("");
    try {
      const address = nextDraft.address.trim();
      const phone = nextDraft.phone.trim();
      const wechatId = nextDraft.wechatId.trim();
      const telegramHandle = nextDraft.telegramHandle.trim();
      const whatsappNumber = nextDraft.whatsappNumber.trim();
      const contactEmail = nextDraft.contactEmail.trim();
      const result = await apiFetch<{
        business: { id: string };
        membership?: {
          businessId: string;
          businessName: string;
          role: "owner" | "admin" | "manager" | "staff" | "viewer";
          status: "active";
        };
      }>("/businesses", {
        method: "POST",
        body: JSON.stringify({
          name: nextDraft.name.trim(),
          category: nextDraft.category.trim(),
          countryRegion: DEFAULT_COUNTRY_REGION,
          city: nextDraft.city.trim(),
          ...(address ? { address } : {}),
          ...(phone ? { phone } : {}),
          ...(wechatId ? { wechatId } : {}),
          ...(telegramHandle ? { telegramHandle } : {}),
          ...(whatsappNumber ? { whatsappNumber } : {}),
          ...(contactEmail ? { contactEmail } : {}),
          timezone: DEFAULT_TIMEZONE,
        }),
      });
      const businessId = result.business.id;
      localStorage.setItem("ateno.lastBusinessId", businessId);
      const seed = result.membership ?? {
        businessId,
        businessName: nextDraft.name.trim(),
        role: "owner" as const,
        status: "active" as const,
      };
      await business.selectBusiness(businessId, seed);
      clearStoredDraft();
      router.replace("/overview");
    } catch (e) {
      const message = e instanceof Error ? e.message : String(e);
      if (message.startsWith("AUTH_REQUIRED")) {
        void auth.refreshSession().finally(() => redirectToSignIn());
        return;
      }
      setError(message);
      setSaving(false);
    }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (stepId === "contact") {
      const phone = draft.phone.trim();
      const wechatId = draft.wechatId.trim();
      const telegramHandle = draft.telegramHandle.trim();
      const whatsappNumber = draft.whatsappNumber.trim();
      const contactEmail = draft.contactEmail.trim();
      if (!phone && !wechatId && !telegramHandle && !whatsappNumber && !contactEmail) {
        setError(t("onboarding.contactRequiredOne"));
        return;
      }
      if (contactEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(contactEmail)) {
        setError(t("onboarding.contactEmailInvalid"));
        return;
      }
      const nextDraft = {
        ...draft,
        phone,
        wechatId,
        telegramHandle,
        whatsappNumber,
        contactEmail,
        countryRegion: DEFAULT_COUNTRY_REGION,
        timezone: DEFAULT_TIMEZONE,
      };
      setDraft(nextDraft);
      writeStoredDraft(nextDraft);
      await completeOnboarding(nextDraft);
      return;
    }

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

    const nextDraft = {
      ...draft,
      [stepId]: value,
      countryRegion: DEFAULT_COUNTRY_REGION,
      timezone: DEFAULT_TIMEZONE,
    };
    setDraft(nextDraft);
    writeStoredDraft(nextDraft);

    if (!isLast) {
      goToStep(stepIndex + 1);
      return;
    }

    await completeOnboarding(nextDraft);
  }

  const progress = Math.round(((stepIndex + 1) / total) * 100);
  const year = new Date().getFullYear();

  // Never flash the global boot loader between steps — wait quietly or keep the form.
  if (auth.isLoading && !hydrated) {
    return <OnboardingQuietShell />;
  }

  if (!auth.isLoading && !auth.isAuthenticated) {
    return <OnboardingQuietShell />;
  }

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
                  className="h-full rounded-full bg-primary transition-[width] duration-300 ease-out"
                  style={{ width: `${progress}%` }}
                />
              </div>
            </div>
          </div>

          <form className="grid gap-5" onSubmit={(event) => void submit(event)}>
            <div
              key={stepId}
              className={cn(
                "grid gap-5",
                stepDirection === "forward"
                  ? "onboarding-step-enter-forward"
                  : "onboarding-step-enter-back",
              )}
            >
              <div>
                <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground">
                  {copy.title}
                </h1>
                <p className="mt-2 text-sm text-muted-foreground">{copy.hint}</p>
              </div>

              <div className="grid gap-2">
                {stepId !== "contact" ? (
                  <Label htmlFor={stepId}>{copy.label}</Label>
                ) : null}
                {stepId === "category" ? (
                  <SelectField
                    id={stepId}
                    value={selectedCategoryId ?? ""}
                    onChange={(value) =>
                      updateCategory((value || "") as BusinessCategoryId | "")
                    }
                    disabled={saving}
                  >
                    <option value="">{copy.placeholder}</option>
                    {BUSINESS_CATEGORY_IDS.map((id) => (
                      <option key={id} value={id}>
                        {t(`onboarding.categories.${id}`)}
                      </option>
                    ))}
                  </SelectField>
                ) : stepId === "city" ? (
                  <>
                    <SelectField
                      id={stepId}
                      value={selectedCityId ?? ""}
                      onChange={(value) =>
                        updateCity((value || "") as ChinaCityId | "")
                      }
                      disabled={saving}
                    >
                      <option value="">{copy.placeholder}</option>
                      {CHINA_CITY_IDS.map((id) => (
                        <option key={id} value={id}>
                          {t(`onboarding.cities.${id}`)}
                        </option>
                      ))}
                    </SelectField>
                    <div className="grid gap-2">
                      <Label htmlFor="address">{t("onboarding.addressLabel")}</Label>
                      <ManualAddressAmapField
                        value={draft.address}
                        city={draft.city}
                        disabled={saving}
                        onAddressChange={updateAddress}
                        onCityChange={updateCity}
                      />
                    </div>
                  </>
                ) : stepId === "contact" ? (
                  <div className="grid gap-4">
                    <div className="grid gap-2">
                      <Label htmlFor="contact-phone">
                        {t("onboarding.contactPhoneLabel")}
                      </Label>
                      <PhoneCountryInput
                        id="contact-phone"
                        value={draft.phone}
                        onChange={(value) => updateContactField("phone", value)}
                        autoFocus
                        disabled={saving}
                        aria-label={t("onboarding.contactPhoneCountry")}
                      />
                    </div>
                    <div className="grid gap-2">
                      <Label htmlFor="contact-wechat">
                        {t("onboarding.contactWechatLabel")}
                      </Label>
                      <Input
                        id="contact-wechat"
                        type="text"
                        value={draft.wechatId}
                        onChange={(event) =>
                          updateContactField(
                            "wechatId",
                            formatWechatId(event.target.value),
                          )
                        }
                        placeholder={t("onboarding.contactWechatPlaceholder")}
                        className="h-12 rounded-xl"
                        disabled={saving}
                        autoComplete="off"
                        spellCheck={false}
                      />
                    </div>
                    <div className="grid gap-2">
                      <Label htmlFor="contact-telegram">
                        {t("onboarding.contactTelegramLabel")}{" "}
                        <span className="font-normal text-muted-foreground">
                          ({t("onboarding.contactOptional")})
                        </span>
                      </Label>
                      <Input
                        id="contact-telegram"
                        type="text"
                        value={draft.telegramHandle}
                        onChange={(event) =>
                          updateContactField(
                            "telegramHandle",
                            formatTelegramHandle(event.target.value),
                          )
                        }
                        placeholder={t("onboarding.contactTelegramPlaceholder")}
                        className="h-12 rounded-xl"
                        disabled={saving}
                        autoComplete="off"
                        spellCheck={false}
                      />
                    </div>
                    <div className="grid gap-2">
                      <Label htmlFor="contact-whatsapp">
                        {t("onboarding.contactWhatsappLabel")}{" "}
                        <span className="font-normal text-muted-foreground">
                          ({t("onboarding.contactOptional")})
                        </span>
                      </Label>
                      <PhoneCountryInput
                        id="contact-whatsapp"
                        value={draft.whatsappNumber}
                        onChange={(value) =>
                          updateContactField("whatsappNumber", value)
                        }
                        disabled={saving}
                        aria-label={t("onboarding.contactWhatsappCountry")}
                      />
                    </div>
                    <div className="grid gap-2">
                      <Label htmlFor="contact-email">
                        {t("onboarding.contactEmailLabel")}{" "}
                        <span className="font-normal text-muted-foreground">
                          ({t("onboarding.contactOptional")})
                        </span>
                      </Label>
                      <Input
                        id="contact-email"
                        type="email"
                        value={draft.contactEmail}
                        onChange={(event) =>
                          updateContactField(
                            "contactEmail",
                            formatContactEmail(event.target.value),
                          )
                        }
                        placeholder={t("onboarding.contactEmailPlaceholder")}
                        className="h-12 rounded-xl"
                        disabled={saving}
                        autoComplete="email"
                      />
                    </div>
                  </div>
                ) : (
                  <Input
                    id={stepId}
                    type="text"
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

              {stepId === "name" && onUseMapSuggestion ? (
                <ManualNameAmapSuggestions
                  query={draft.name}
                  city={draft.city}
                  onSelect={onUseMapSuggestion}
                />
              ) : null}

              {error ? (
                <p className="m-0 text-sm text-destructive">{error}</p>
              ) : null}
            </div>

            <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between">
              <Button
                type="button"
                variant="outline"
                className="h-11 w-full gap-2 px-5 sm:w-auto"
                disabled={saving || (stepIndex === 0 && !onBackToChooser)}
                onClick={() => {
                  if (stepIndex === 0) {
                    onBackToChooser?.();
                    return;
                  }
                  goToStep(stepIndex - 1);
                }}
              >
                <ArrowLeft className="h-4 w-4" aria-hidden />
                {t("common.back")}
              </Button>
              <Button
                type="submit"
                className="h-11 w-full gap-2 px-5 sm:w-auto"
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

function BusinessOnboardingInner() {
  const t = useT();
  const auth = useAuth();
  const business = useBusiness();
  const router = useRouter();
  const searchParams = useSearchParams();
  const modeParam = searchParams.get("mode");
  const resolvedMode =
    modeParam === "manual" || modeParam === "import" || modeParam === "resume"
      ? modeParam
      : "chooser";
  const [mode, setMode] = useState<"chooser" | "manual" | "import" | "resume">(
    resolvedMode,
  );
  const [importSeed, setImportSeed] = useState<MapSearchResult | null>(null);
  const [hasDraft, setHasDraft] = useState(false);
  const [ownerNameState, setOwnerNameState] = useState<
    "pending" | "needed" | "ready"
  >("pending");
  const ownerNameCheckedRef = useRef(false);

  useEffect(() => {
    setMode(resolvedMode);
  }, [resolvedMode]);

  useEffect(() => {
    setHasDraft(Boolean(readStorageItem(DRAFT_STORAGE_KEY)));
  }, []);

  function goToChooser() {
    const params = new URLSearchParams(window.location.search);
    params.delete("mode");
    params.delete("step");
    const qs = params.toString();
    setImportSeed(null);
    setMode("chooser");
    router.replace(qs ? `/onboarding/business?${qs}` : "/onboarding/business");
  }

  function selectMode(next: "manual" | "import" | "resume") {
    const params = new URLSearchParams(window.location.search);
    params.set("mode", next);
    if (next === "import") params.delete("step");
    if (next !== "import") setImportSeed(null);
    // Update local mode first so the UI does not wait on a route suspend/loader.
    setMode(next);
    router.replace(`/onboarding/business?${params.toString()}`);
  }

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace("/sign-in?returnTo=/onboarding/business");
    }
  }, [auth.isLoading, auth.isAuthenticated, router]);

  useEffect(() => {
    if (auth.isLoading || !auth.isAuthenticated) return;
    // Do not re-enter a global loading gate after the first successful check —
    // that was flashing AppBootLoader between chooser / manual / import steps.
    if (ownerNameCheckedRef.current) return;
    let cancelled = false;
    void apiFetch<{
      user: { email: string; displayName: string; lastName?: string | null };
    }>("/me")
      .then((res) => {
        if (cancelled) return;
        ownerNameCheckedRef.current = true;
        if (
          needsOwnerPersonName({
            displayName: res.user?.displayName,
            lastName: res.user?.lastName,
            email: res.user?.email,
          })
        ) {
          setOwnerNameState("needed");
          const params = new URLSearchParams(window.location.search);
          const returnTo = `/onboarding/business${params.toString() ? `?${params.toString()}` : ""}`;
          router.replace(`/onboarding/name?returnTo=${encodeURIComponent(returnTo)}`);
          return;
        }
        setOwnerNameState("ready");
      })
      .catch(() => {
        if (cancelled) return;
        ownerNameCheckedRef.current = true;
        setOwnerNameState("needed");
        router.replace(
          `/onboarding/name?returnTo=${encodeURIComponent("/onboarding/business")}`,
        );
      });
    return () => {
      cancelled = true;
    };
  }, [auth.isLoading, auth.isAuthenticated, router]);

  if (!auth.isLoading && !auth.isAuthenticated) {
    return <OnboardingQuietShell />;
  }
  if (auth.isLoading || ownerNameState === "pending") {
    return <OnboardingQuietShell />;
  }
  if (ownerNameState === "needed") {
    return <OnboardingQuietShell />;
  }
  if (mode === "manual" || mode === "resume") {
    return (
      <ManualBusinessOnboarding
        onBackToChooser={goToChooser}
        onUseMapSuggestion={(result) => {
          setImportSeed(result);
          selectMode("import");
        }}
      />
    );
  }
  if (mode === "import") {
    return (
      <main className="flex min-h-svh items-start justify-center bg-background px-4 py-10 sm:px-6">
        <Card className="w-full max-w-xl p-5 sm:p-7">
          <AmapBusinessImport
            initialResult={importSeed}
            onBackToChooser={goToChooser}
            onComplete={(id, membership) => {
              void business.selectBusiness(id, membership).then(() => {
                clearStoredDraft();
                router.replace("/overview");
              });
            }}
          />
        </Card>
      </main>
    );
  }
  return (
    <main className="flex min-h-svh items-start justify-center bg-background px-4 py-10 sm:px-6">
      <Card className="w-full max-w-xl p-5 sm:p-7">
        <div className="mb-6">
          <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
            {t("onboarding.eyebrow")}
          </p>
          <h1 className="mt-2 text-2xl font-semibold">
            {t("onboarding.import.chooseTitle")}
          </h1>
        </div>
        <div className="grid gap-3">
          <button
            type="button"
            className="relative rounded-xl border-2 border-black bg-background p-4 pt-5 text-left hover:bg-muted"
            onClick={() => selectMode("import")}
          >
            <span className="absolute -top-2.5 right-3 rounded-full bg-black px-2.5 py-0.5 text-xs font-medium text-white shadow-sm">
              {t("onboarding.import.recommended")}
            </span>
            <span className="flex items-center gap-2">
              <MapPin className="h-5 w-5 shrink-0" aria-hidden />
              <span className="font-medium">
                {t("onboarding.import.chooseMap")}
              </span>
            </span>
            <span className="mt-1 block text-sm text-muted-foreground">
              {t("onboarding.import.chooseMapHint")}
            </span>
          </button>
          <button
            type="button"
            className="rounded-xl border border-border p-4 text-left hover:bg-muted"
            onClick={() => selectMode("manual")}
          >
            <span className="flex items-center gap-2">
              <FilePenLine className="h-5 w-5 shrink-0" aria-hidden />
              <span className="font-medium">
                {t("onboarding.import.chooseManual")}
              </span>
            </span>
            <span className="mt-1 block text-sm text-muted-foreground">
              {t("onboarding.import.chooseManualHint")}
            </span>
          </button>
          {hasDraft ? (
            <button
              type="button"
              className="rounded-xl border border-border p-4 text-left hover:bg-muted"
              onClick={() => selectMode("resume")}
            >
              <span className="flex items-center gap-2">
                <History className="h-5 w-5 shrink-0" aria-hidden />
                <span className="font-medium">
                  {t("onboarding.import.chooseResume")}
                </span>
              </span>
              <span className="mt-1 block text-sm text-muted-foreground">
                {t("onboarding.import.chooseResumeHint")}
              </span>
            </button>
          ) : null}
        </div>
      </Card>
    </main>
  );
}

export default function BusinessOnboarding() {
  return (
    <Suspense fallback={<OnboardingQuietShell />}>
      <BusinessOnboardingInner />
    </Suspense>
  );
}
