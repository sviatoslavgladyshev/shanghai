"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import {
  Building2,
  Bell,
  Languages,
  LogOut,
  Monitor,
  Moon,
  Palette,
  Shield,
  Sun,
  Trash2,
  User,
  Users,
} from "lucide-react";
import { PageHeader } from "@/components/shared/page-header";
import { ConfirmActionDialog } from "@/components/shared/form-dialog";
import { ErrorState } from "@/components/shared/empty-state";
import { ImageUploadField } from "@/components/shared/image-upload-field";
import { roleLabel } from "@/components/workspace/role-labels";
import { LocaleFlag } from "@/components/i18n/locale-flag";
import { Button, Card, Input, Label } from "@/components/ui";
import { VerificationBadge } from "@/components/shared/verification-badge";
import { apiFetch } from "@/lib/api";
import { authErrorMessage } from "@/lib/auth-utils";
import { useAuth } from "@/lib/auth-context";
import { useBusiness } from "@/lib/business-context";
import { uploadViaPresign, LOGO_IMAGE_SPEC, BANNER_IMAGE_SPEC } from "@/lib/media-upload";
import { canManageMembers, canWriteOps } from "@/lib/permissions";
import { COMMON_TIMEZONES } from "@/lib/format-business";
import { useT, useLocale, LOCALE_LABELS, type AppLocale } from "@/lib/i18n";
import { LanguageMenu } from "@/components/i18n/language-menu";
import { useTheme, type ThemePreference } from "@/lib/theme";
import { cn } from "@/lib/utils";
import {
  AppBusinessPreview,
  type AppBusinessPreviewModel,
} from "@/components/settings/app-business-preview";

const outlineLinkClass =
  "inline-flex h-9 w-auto items-center justify-center rounded-xl border border-border bg-background px-4 text-sm font-medium text-foreground no-underline transition-colors hover:bg-muted";

type SettingsSection =
  | "profile"
  | "appearance"
  | "language"
  | "business"
  | "team"
  | "notifications"
  | "security";

const SETTINGS_SECTIONS: SettingsSection[] = [
  "profile",
  "appearance",
  "language",
  "business",
  "team",
  "notifications",
  "security",
];

function isSettingsSection(value: string | null): value is SettingsSection {
  return value != null && (SETTINGS_SECTIONS as string[]).includes(value);
}

type BusinessProfile = {
  name?: string;
  nameZh?: string | null;
  nameEn?: string | null;
  category?: string | null;
  countryRegion?: string | null;
  city?: string | null;
  district?: string | null;
  address?: string | null;
  addressZh?: string | null;
  metro?: string | null;
  contactEmail?: string | null;
  phone?: string | null;
  telegramHandle?: string | null;
  whatsappNumber?: string | null;
  wechatId?: string | null;
  timezone?: string | null;
  description?: string | null;
  priceRange?: string | null;
  russianSpeaking?: boolean | null;
  englishSpeaking?: boolean | null;
  passportRequired?: boolean | null;
  chinesePhoneRequired?: boolean | null;
  chineseIdRequired?: boolean | null;
  reservationRequired?: boolean | null;
  paymentMethods?: string[] | null;
  verificationState?: string | null;
  logoUrl?: string | null;
  bannerUrl?: string | null;
  latitude?: number | null;
  longitude?: number | null;
};

const PAYMENT_OPTIONS = ["Alipay", "WeChat Pay", "Card", "Cash", "UnionPay"] as const;

type Identity = {
  user: {
    sub: string;
    email: string;
    displayName: string;
    avatarUrl?: string | null;
  };
  memberships: unknown[];
};

function initialsFromLabel(value: string) {
  const parts = value.trim().split(/[\s@._-]+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0] ?? ""}${parts[1][0] ?? ""}`.toUpperCase();
}

const SECTIONS: Array<{
  id: SettingsSection;
  labelKey: string;
  icon: typeof User;
}> = [
  { id: "profile", labelKey: "pages.settings.profile", icon: User },
  { id: "appearance", labelKey: "pages.settings.appearance", icon: Palette },
  { id: "language", labelKey: "pages.settings.language", icon: Languages },
  { id: "business", labelKey: "pages.settings.business", icon: Building2 },
  { id: "team", labelKey: "pages.settings.team", icon: Users },
  { id: "notifications", labelKey: "pages.settings.notifications", icon: Bell },
  { id: "security", labelKey: "pages.settings.security", icon: Shield },
];

type BusinessFormState = {
  name: string;
  nameZh: string;
  nameEn: string;
  category: string;
  countryRegion: string;
  city: string;
  district: string;
  address: string;
  addressZh: string;
  metro: string;
  contactEmail: string;
  phone: string;
  telegramHandle: string;
  whatsappNumber: string;
  wechatId: string;
  timezone: string;
  description: string;
  priceRange: string;
  russianSpeaking: boolean;
  englishSpeaking: boolean;
  passportRequired: boolean;
  chinesePhoneRequired: boolean;
  chineseIdRequired: boolean;
  reservationRequired: boolean;
  paymentMethods: string[];
};

const emptyBusinessForm: BusinessFormState = {
  name: "",
  nameZh: "",
  nameEn: "",
  category: "",
  countryRegion: "",
  city: "",
  district: "",
  address: "",
  addressZh: "",
  metro: "",
  contactEmail: "",
  phone: "",
  telegramHandle: "",
  whatsappNumber: "",
  wechatId: "",
  timezone: "Asia/Shanghai",
  description: "",
  priceRange: "¥¥",
  russianSpeaking: false,
  englishSpeaking: false,
  passportRequired: false,
  chinesePhoneRequired: false,
  chineseIdRequired: false,
  reservationRequired: false,
  paymentMethods: ["Alipay", "WeChat Pay"],
};

function profileFromData(data?: BusinessProfile): BusinessFormState {
  if (!data) return { ...emptyBusinessForm, paymentMethods: [...emptyBusinessForm.paymentMethods] };
  return {
    name: String(data.name ?? ""),
    nameZh: String(data.nameZh ?? ""),
    nameEn: String(data.nameEn ?? ""),
    category: String(data.category ?? ""),
    countryRegion: String(data.countryRegion ?? ""),
    city: String(data.city ?? ""),
    district: String(data.district ?? ""),
    address: String(data.address ?? ""),
    addressZh: String(data.addressZh ?? ""),
    metro: String(data.metro ?? ""),
    contactEmail: String(data.contactEmail ?? ""),
    phone: String(data.phone ?? ""),
    telegramHandle: String(data.telegramHandle ?? ""),
    whatsappNumber: String(data.whatsappNumber ?? ""),
    wechatId: String(data.wechatId ?? ""),
    timezone: String(data.timezone || "Asia/Shanghai"),
    description: String(data.description ?? ""),
    priceRange: String(data.priceRange || "¥¥"),
    russianSpeaking: Boolean(data.russianSpeaking),
    englishSpeaking: Boolean(data.englishSpeaking),
    passportRequired: Boolean(data.passportRequired),
    chinesePhoneRequired: Boolean(data.chinesePhoneRequired),
    chineseIdRequired: Boolean(data.chineseIdRequired),
    reservationRequired: Boolean(data.reservationRequired),
    paymentMethods: Array.isArray(data.paymentMethods) && data.paymentMethods.length
      ? data.paymentMethods.map(String)
      : ["Alipay", "WeChat Pay"],
  };
}

export function SettingsPanel({ enabled }: { enabled: boolean }) {
  const t = useT();
  const { locale, setLocale, locales } = useLocale();
  const auth = useAuth();
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const qc = useQueryClient();
  const { preference, setPreference } = useTheme();
  const searchParams = useSearchParams();
  const sectionFromUrl = searchParams.get("section");

  const [section, setSection] = useState<SettingsSection>(() =>
    isSettingsSection(sectionFromUrl) ? sectionFromUrl : "profile",
  );
  const [displayName, setDisplayName] = useState("");
  const [profileMessage, setProfileMessage] = useState("");
  const [businessForm, setBusinessForm] = useState(emptyBusinessForm);
  const [businessMessage, setBusinessMessage] = useState("");
  const [businessBaseline, setBusinessBaseline] = useState(emptyBusinessForm);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [deleteError, setDeleteError] = useState("");

  const canEditBusiness = canWriteOps(business.permissions, business.role);
  const canManageTeam = canManageMembers(business.role, business.permissions);
  const visibleSections = useMemo(
    () =>
      SECTIONS.filter((item) => {
        if (item.id === "business") return canEditBusiness;
        if (item.id === "team") return canManageTeam;
        return true;
      }),
    [canEditBusiness, canManageTeam],
  );

  useEffect(() => {
    if (visibleSections.some((item) => item.id === section)) return;
    setSection(visibleSections[0]?.id ?? "profile");
  }, [section, visibleSections]);

  useEffect(() => {
    if (!isSettingsSection(sectionFromUrl)) return;
    if (!visibleSections.some((item) => item.id === sectionFromUrl)) return;
    setSection(sectionFromUrl);
  }, [sectionFromUrl, visibleSections]);

  const identity = useQuery({
    queryKey: ["identity"],
    queryFn: () => apiFetch<Identity>("/me"),
    enabled,
  });

  const details = useQuery({
    queryKey: ["business", businessId, "profile"],
    queryFn: () => apiFetch<BusinessProfile>(`/businesses/${businessId}`),
    enabled: enabled && !!businessId,
  });

  useEffect(() => {
    if (identity.data?.user.displayName != null) {
      setDisplayName(identity.data.user.displayName);
    }
  }, [identity.data?.user.displayName]);

  useEffect(() => {
    if (!details.data) return;
    const next = profileFromData(details.data);
    setBusinessForm(next);
    setBusinessBaseline(next);
  }, [details.data]);

  const saveProfile = useMutation({
    mutationFn: (name: string) =>
      apiFetch("/me", {
        method: "PATCH",
        body: JSON.stringify({ displayName: name }),
      }),
    onSuccess: async () => {
      setProfileMessage(t("pages.settings.profileSaved"));
      await qc.invalidateQueries({ queryKey: ["identity"] });
    },
    onError: (error) =>
      setProfileMessage(
        error instanceof Error ? error.message : String(error),
      ),
  });

  const saveBusiness = useMutation({
    mutationFn: (body: Record<string, unknown>) =>
      apiFetch(`/businesses/${businessId}`, {
        method: "PATCH",
        body: JSON.stringify(body),
      }),
    onSuccess: async () => {
      setBusinessMessage(t("pages.settings.businessSaved"));
      await Promise.all([
        qc.invalidateQueries({ queryKey: ["business", businessId, "profile"] }),
        business.refreshBusinesses(),
      ]);
    },
    onError: (error) =>
      setBusinessMessage(
        error instanceof Error ? error.message : String(error),
      ),
  });

  const resolveMetro = useMutation({
    mutationFn: () =>
      apiFetch<{ metro: string }>(`/businesses/${businessId}/resolve-metro`, {
        method: "POST",
        body: JSON.stringify({}),
      }),
    onSuccess: async (data) => {
      const metro = String(data.metro ?? "").trim();
      if (!metro) return;
      setBusinessForm((prev) => ({ ...prev, metro }));
      setBusinessBaseline((prev) => ({ ...prev, metro }));
      setBusinessMessage(t("pages.settings.metroResolved"));
      await qc.invalidateQueries({ queryKey: ["business", businessId, "profile"] });
    },
    onError: (error) =>
      setBusinessMessage(
        error instanceof Error ? error.message : String(error),
      ),
  });

  const autoMetroTried = useRef(false);
  const resolveMetroMutate = resolveMetro.mutate;
  useEffect(() => {
    if (!details.data || !canEditBusiness || autoMetroTried.current) return;
    if (String(details.data.metro ?? "").trim()) return;
    if (details.data.latitude == null || details.data.longitude == null) return;
    autoMetroTried.current = true;
    resolveMetroMutate();
  }, [details.data, canEditBusiness, resolveMetroMutate]);

  const businessDirty = useMemo(
    () => JSON.stringify(businessForm) !== JSON.stringify(businessBaseline),
    [businessForm, businessBaseline],
  );

  const previewModel: AppBusinessPreviewModel = {
    ...businessForm,
    logoUrl: details.data?.logoUrl ?? null,
    bannerUrl: details.data?.bannerUrl ?? null,
    locale: locale === "zh-Hans" ? "zh" : locale === "en" ? "en" : "ru",
  };

  const profileDirty =
    displayName.trim() !== (identity.data?.user.displayName ?? "").trim();

  const themeCards: Array<{
    id: ThemePreference;
    label: string;
    description: string;
    icon: typeof Sun;
  }> = useMemo(
    () => [
      {
        id: "light",
        label: t("pages.settings.themeLight"),
        description: t("pages.settings.themeLight"),
        icon: Sun,
      },
      {
        id: "dark",
        label: t("pages.settings.themeDark"),
        description: t("pages.settings.themeDark"),
        icon: Moon,
      },
      {
        id: "system",
        label: t("pages.settings.themeSystem"),
        description: t("pages.settings.themeSystem"),
        icon: Monitor,
      },
    ],
    [t],
  );

  const appNameFields = useMemo(
    () =>
      [
        {
          key: "name" as const,
          labelKey: "pages.settings.fieldName",
          hintKey: "pages.settings.fieldNameHint",
        },
        {
          key: "nameZh" as const,
          labelKey: "pages.settings.fieldNameZh",
          hintKey: "pages.settings.fieldNameZhHint",
        },
        {
          key: "nameEn" as const,
          labelKey: "pages.settings.fieldNameEn",
          hintKey: "pages.settings.fieldNameEnHint",
        },
        {
          key: "category" as const,
          labelKey: "pages.settings.fieldCategory",
          hintKey: null,
        },
        {
          key: "priceRange" as const,
          labelKey: "pages.settings.fieldPriceRange",
          hintKey: "pages.settings.fieldPriceRangeHint",
        },
      ] as const,
    [],
  );

  const addressFields = useMemo(
    () =>
      [
        { key: "countryRegion" as const, labelKey: "pages.settings.fieldCountryRegion" },
        { key: "city" as const, labelKey: "pages.settings.fieldCity" },
        { key: "district" as const, labelKey: "pages.settings.fieldDistrict" },
        { key: "addressZh" as const, labelKey: "pages.settings.fieldAddressZh" },
        { key: "address" as const, labelKey: "pages.settings.fieldAddress" },
      ] as const,
    [],
  );

  const contactFields = useMemo(
    () =>
      [
        { key: "contactEmail" as const, labelKey: "pages.settings.fieldContactEmail" },
        { key: "phone" as const, labelKey: "pages.settings.fieldPhone" },
        { key: "telegramHandle" as const, labelKey: "pages.settings.fieldTelegram" },
        { key: "whatsappNumber" as const, labelKey: "pages.settings.fieldWhatsapp" },
        { key: "wechatId" as const, labelKey: "pages.settings.fieldWechat" },
      ] as const,
    [],
  );

  const visitorFlags = useMemo(
    () =>
      [
        { key: "russianSpeaking" as const, labelKey: "pages.settings.appPreviewRussian" },
        { key: "englishSpeaking" as const, labelKey: "pages.settings.appPreviewEnglish" },
        { key: "passportRequired" as const, labelKey: "pages.settings.appPreviewPassport" },
        {
          key: "chinesePhoneRequired" as const,
          labelKey: "pages.settings.appPreviewChinesePhone",
        },
        { key: "chineseIdRequired" as const, labelKey: "pages.settings.appPreviewChineseId" },
        {
          key: "reservationRequired" as const,
          labelKey: "pages.settings.appPreviewReservation",
        },
      ] as const,
    [],
  );

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.settings.title")}
        description={t("pages.settings.subtitle")}
        actions={
          <VerificationBadge
            state={
              details.data?.verificationState ??
              business.activeBusiness?.verificationState
            }
            variant="text"
            withPrefix
          />
        }
      />

      <div className="flex flex-col gap-5 lg:flex-row lg:items-start">
        <nav
          className="hidden w-full shrink-0 lg:block lg:w-[240px]"
          aria-label={t("pages.settings.sectionsNav")}
        >
          <Card className="overflow-hidden rounded-2xl border-border p-2 shadow-sm">
            {visibleSections.map((item) => {
              const Icon = item.icon;
              const active = section === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  className={cn(
                    "flex w-full items-center gap-2.5 rounded-xl px-3 py-2.5 text-left text-sm transition-colors",
                    active
                      ? "bg-muted font-medium text-foreground"
                      : "text-muted-foreground hover:bg-muted/60 hover:text-foreground",
                  )}
                  onClick={() => setSection(item.id)}
                >
                  <Icon className="h-4 w-4 shrink-0" aria-hidden />
                  {t(item.labelKey)}
                </button>
              );
            })}
          </Card>
        </nav>

        <div className="lg:hidden">
          <Label htmlFor="settings-section" className="sr-only">
            {t("pages.settings.sectionSelect")}
          </Label>
          <select
            id="settings-section"
            className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
            value={section}
            onChange={(event) =>
              setSection(event.target.value as SettingsSection)
            }
          >
            {visibleSections.map((item) => (
              <option key={item.id} value={item.id}>
                {t(item.labelKey)}
              </option>
            ))}
          </select>
        </div>

        <div className="min-w-0 flex-1 space-y-4 lg:max-w-3xl">
          {section === "profile" ? (
            <Card className="space-y-4 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.profile")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.profileHint")}
                </p>
              </div>
              {identity.isError ? (
                <ErrorState
                  message={
                    identity.error instanceof Error
                      ? identity.error.message
                      : t("pages.settings.profileLoadError")
                  }
                  onRetry={() => void identity.refetch()}
                />
              ) : (
                <div className="space-y-4">
                  <ImageUploadField
                    label={t("pages.settings.profilePhoto")}
                    hint={t("pages.settings.uploadHint")}
                    imageUrl={identity.data?.user.avatarUrl}
                    initials={initialsFromLabel(
                      displayName.trim() ||
                        identity.data?.user.email ||
                        t("common.account"),
                    )}
                    disabled={identity.isLoading}
                    onUpload={async (file) => {
                      await uploadViaPresign({
                        file,
                        presignPath: "/me/avatar/presign",
                        confirmPath: "/me/avatar",
                      });
                      await qc.invalidateQueries({ queryKey: ["identity"] });
                    }}
                    onRemove={
                      identity.data?.user.avatarUrl
                        ? async () => {
                            await apiFetch("/me/avatar", { method: "DELETE" });
                            await qc.invalidateQueries({
                              queryKey: ["identity"],
                            });
                          }
                        : undefined
                    }
                  />
                  <div className="space-y-2">
                    <Label htmlFor="profile-name">{t("pages.settings.displayNameLabel")}</Label>
                    <Input
                      id="profile-name"
                      value={displayName}
                      onChange={(event) => {
                        setDisplayName(event.target.value);
                        setProfileMessage("");
                      }}
                      className="h-11 rounded-xl"
                      disabled={identity.isLoading || saveProfile.isPending}
                    />
                  </div>
                  <div className="space-y-2">
                    <Label htmlFor="profile-email">Email</Label>
                    <Input
                      id="profile-email"
                      value={identity.data?.user.email ?? ""}
                      readOnly
                      className="h-11 rounded-xl bg-muted/40"
                    />
                    <p className="m-0 text-xs text-muted-foreground">
                      {t("pages.settings.emailLoginNote")}
                    </p>
                  </div>
                  <div className="space-y-2">
                    <Label>{t("pages.settings.businessRole")}</Label>
                    <p className="m-0 text-sm text-foreground">
                      {business.role ? roleLabel(business.role, locale) : "—"}
                    </p>
                  </div>
                  {profileMessage ? (
                    <p
                      className={cn(
                        "m-0 text-sm",
                        saveProfile.isError
                          ? "text-destructive"
                          : "text-muted-foreground",
                      )}
                    >
                      {profileMessage}
                    </p>
                  ) : null}
                  <Button
                    type="button"
                    className="h-10 w-auto rounded-xl"
                    disabled={
                      !profileDirty ||
                      !displayName.trim() ||
                      saveProfile.isPending
                    }
                    onClick={() => {
                      setProfileMessage("");
                      saveProfile.mutate(displayName.trim());
                    }}
                  >
                    {saveProfile.isPending ? t("common.saving") : t("common.saveShort")}
                  </Button>
                </div>
              )}
            </Card>
          ) : null}

          {section === "appearance" ? (
            <Card className="space-y-4 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.appearance")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("common.theme")}
                </p>
              </div>
              <div className="grid gap-3 sm:grid-cols-3">
                {themeCards.map((card) => {
                  const Icon = card.icon;
                  const active = preference === card.id;
                  return (
                    <button
                      key={card.id}
                      type="button"
                      className={cn(
                        "rounded-2xl border p-4 text-left transition-colors",
                        active
                          ? "border-foreground/30 bg-muted"
                          : "border-border hover:bg-muted/50",
                      )}
                      onClick={() => setPreference(card.id)}
                    >
                      <Icon className="h-5 w-5 text-foreground" aria-hidden />
                      <p className="m-0 mt-3 text-sm font-semibold">
                        {card.label}
                      </p>
                      <p className="m-0 mt-1 text-xs text-muted-foreground">
                        {card.description}
                      </p>
                    </button>
                  );
                })}
              </div>
            </Card>
          ) : null}

          {section === "language" ? (
            <Card className="space-y-4 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.language")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.languageHint")}
                </p>
              </div>
              <div className="grid gap-3 sm:grid-cols-3">
                {locales.map((item) => {
                  const active = locale === item;
                  return (
                    <button
                      key={item}
                      type="button"
                      className={cn(
                        "rounded-2xl border p-4 text-left transition-colors",
                        active
                          ? "border-foreground/30 bg-muted"
                          : "border-border hover:bg-muted/50",
                      )}
                      onClick={() => setLocale(item as AppLocale)}
                    >
                      <LocaleFlag locale={item} className="h-6 w-9 rounded-[4px]" />
                      <p className="m-0 mt-3 text-sm font-semibold">
                        {LOCALE_LABELS[item]}
                      </p>
                    </button>
                  );
                })}
              </div>
              <div className="flex items-center gap-3 sm:hidden">
                <LanguageMenu compact={false} />
              </div>
            </Card>
          ) : null}

          {section === "business" ? (
            <div className="grid gap-5 xl:grid-cols-[minmax(0,1fr)_340px]">
            <Card className="space-y-4 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.business")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.businessHint")}
                </p>
              </div>
              <VerificationBadge
                state={
                  details.data?.verificationState ??
                  business.activeBusiness?.verificationState
                }
                variant="text"
                withPrefix
                className="mt-3"
              />
              {details.isLoading ? (
                <p className="m-0 text-sm text-muted-foreground">{t("common.loading")}</p>
              ) : null}
              {details.isError ? (
                <ErrorState
                  message={
                    details.error instanceof Error
                      ? details.error.message
                      : t("pages.settings.businessLoadError")
                  }
                  onRetry={() => void details.refetch()}
                />
              ) : null}
              {details.data ? (
                <form
                  className="space-y-4"
                  onSubmit={(event) => {
                    event.preventDefault();
                    setBusinessMessage("");
                    saveBusiness.mutate({
                      name: businessForm.name.trim(),
                      nameZh: businessForm.nameZh.trim() || null,
                      nameEn: businessForm.nameEn.trim() || null,
                      category: businessForm.category.trim(),
                      countryRegion: businessForm.countryRegion.trim(),
                      city: businessForm.city.trim(),
                      district: businessForm.district.trim() || null,
                      address: businessForm.address.trim(),
                      addressZh: businessForm.addressZh.trim() || null,
                      metro: businessForm.metro.trim() || null,
                      contactEmail: businessForm.contactEmail.trim(),
                      phone: businessForm.phone.trim(),
                      telegramHandle: businessForm.telegramHandle.trim(),
                      whatsappNumber: businessForm.whatsappNumber.trim(),
                      wechatId: businessForm.wechatId.trim(),
                      timezone: businessForm.timezone,
                      description: businessForm.description.trim(),
                      priceRange: businessForm.priceRange.trim() || "¥¥",
                      russianSpeaking: businessForm.russianSpeaking,
                      englishSpeaking: businessForm.englishSpeaking,
                      passportRequired: businessForm.passportRequired,
                      chinesePhoneRequired: businessForm.chinesePhoneRequired,
                      chineseIdRequired: businessForm.chineseIdRequired,
                      reservationRequired: businessForm.reservationRequired,
                      paymentMethods: businessForm.paymentMethods,
                    });
                  }}
                >
                  <ImageUploadField
                    label={t("pages.settings.logo")}
                    hint={t("pages.settings.logoUploadHint")}
                    imageUrl={details.data.logoUrl}
                    initials={initialsFromLabel(
                      businessForm.name ||
                        business.activeBusiness?.businessName ||
                        t("pages.settings.appPreviewFallbackName").slice(0, 1),
                    )}
                    shape="square"
                    disabled={!canEditBusiness}
                    onUpload={async (file) => {
                      await uploadViaPresign({
                        file,
                        presignPath: `/businesses/${businessId}/logo/presign`,
                        confirmPath: `/businesses/${businessId}/logo`,
                        dimensionSpec: LOGO_IMAGE_SPEC,
                      });
                      await Promise.all([
                        qc.invalidateQueries({
                          queryKey: ["business", businessId, "profile"],
                        }),
                        qc.invalidateQueries({ queryKey: ["identity"] }),
                        business.refreshBusinesses(),
                      ]);
                    }}
                    onRemove={
                      details.data.logoUrl
                        ? async () => {
                            await apiFetch(`/businesses/${businessId}/logo`, {
                              method: "DELETE",
                            });
                            await Promise.all([
                              qc.invalidateQueries({
                                queryKey: ["business", businessId, "profile"],
                              }),
                              qc.invalidateQueries({ queryKey: ["identity"] }),
                              business.refreshBusinesses(),
                            ]);
                          }
                        : undefined
                    }
                  />

                  <ImageUploadField
                    label={t("pages.settings.banner")}
                    hint={t("pages.settings.bannerUploadHint")}
                    imageUrl={details.data.bannerUrl}
                    initials=""
                    shape="banner"
                    disabled={!canEditBusiness}
                    onUpload={async (file) => {
                      await uploadViaPresign({
                        file,
                        presignPath: `/businesses/${businessId}/banner/presign`,
                        confirmPath: `/businesses/${businessId}/banner`,
                        dimensionSpec: BANNER_IMAGE_SPEC,
                      });
                      await qc.invalidateQueries({
                        queryKey: ["business", businessId, "profile"],
                      });
                    }}
                    onRemove={
                      details.data.bannerUrl
                        ? async () => {
                            await apiFetch(`/businesses/${businessId}/banner`, {
                              method: "DELETE",
                            });
                            await qc.invalidateQueries({
                              queryKey: ["business", businessId, "profile"],
                            });
                          }
                        : undefined
                    }
                  />

                  <p className="m-0 text-sm font-semibold text-foreground">
                    {t("pages.settings.appNamesSection")}
                  </p>
                  {appNameFields.map(({ key, labelKey, hintKey }) => (
                    <div key={key} className="space-y-2">
                      <Label htmlFor={`biz-${key}`}>{t(labelKey)}</Label>
                      <Input
                        id={`biz-${key}`}
                        value={String(businessForm[key])}
                        onChange={(event) => {
                          setBusinessForm((prev) => ({
                            ...prev,
                            [key]: event.target.value,
                          }));
                          setBusinessMessage("");
                        }}
                        className="h-11 rounded-xl"
                      />
                      {hintKey ? (
                        <p className="m-0 text-xs text-muted-foreground">{t(hintKey)}</p>
                      ) : null}
                    </div>
                  ))}

                  <p className="m-0 pt-2 text-sm font-semibold text-foreground">
                    {t("pages.settings.addressSection")}
                  </p>
                  {addressFields.map(({ key, labelKey }) => (
                    <div key={key} className="space-y-2">
                      <Label htmlFor={`biz-${key}`}>{t(labelKey)}</Label>
                      <Input
                        id={`biz-${key}`}
                        value={String(businessForm[key])}
                        onChange={(event) => {
                          setBusinessForm((prev) => ({
                            ...prev,
                            [key]: event.target.value,
                          }));
                          setBusinessMessage("");
                        }}
                        className="h-11 rounded-xl"
                      />
                    </div>
                  ))}

                  <div className="space-y-2">
                    <Label htmlFor="biz-metro">{t("pages.settings.fieldMetro")}</Label>
                    <div className="flex gap-2">
                      <Input
                        id="biz-metro"
                        value={businessForm.metro}
                        onChange={(event) => {
                          setBusinessForm((prev) => ({
                            ...prev,
                            metro: event.target.value,
                          }));
                          setBusinessMessage("");
                        }}
                        className="h-11 rounded-xl"
                        placeholder={t("pages.settings.metroPlaceholder")}
                      />
                      <Button
                        type="button"
                        variant="outline"
                        className="h-11 shrink-0 rounded-xl"
                        disabled={
                          !canEditBusiness ||
                          resolveMetro.isPending ||
                          details.data.latitude == null ||
                          details.data.longitude == null
                        }
                        onClick={() => resolveMetro.mutate()}
                      >
                        {resolveMetro.isPending ? "…" : t("pages.settings.metroFromMap")}
                      </Button>
                    </div>
                    <p className="m-0 text-xs text-muted-foreground">
                      {t("pages.settings.metroHint")}
                    </p>
                  </div>

                  <p className="m-0 pt-2 text-sm font-semibold text-foreground">
                    {t("pages.settings.contactsSection")}
                  </p>
                  {contactFields.map(({ key, labelKey }) => (
                    <div key={key} className="space-y-2">
                      <Label htmlFor={`biz-${key}`}>{t(labelKey)}</Label>
                      <Input
                        id={`biz-${key}`}
                        value={String(businessForm[key])}
                        onChange={(event) => {
                          setBusinessForm((prev) => ({
                            ...prev,
                            [key]: event.target.value,
                          }));
                          setBusinessMessage("");
                        }}
                        className="h-11 rounded-xl"
                        placeholder={
                          key === "telegramHandle"
                            ? t("pages.settings.telegramPlaceholder")
                            : key === "whatsappNumber"
                              ? t("pages.settings.whatsappPlaceholder")
                              : key === "wechatId"
                                ? "WeChat ID"
                                : undefined
                        }
                      />
                    </div>
                  ))}

                  <div className="space-y-2">
                    <Label htmlFor="biz-timezone">{t("pages.settings.fieldTimezone")}</Label>
                    <select
                      id="biz-timezone"
                      className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
                      value={businessForm.timezone}
                      onChange={(event) => {
                        setBusinessForm((prev) => ({
                          ...prev,
                          timezone: event.target.value,
                        }));
                        setBusinessMessage("");
                      }}
                    >
                      {COMMON_TIMEZONES.map((tz) => (
                        <option key={tz.value} value={tz.value}>
                          {tz.label}
                        </option>
                      ))}
                    </select>
                  </div>
                  <div className="space-y-2">
                    <Label htmlFor="biz-description">{t("pages.settings.fieldDescription")}</Label>
                    <textarea
                      id="biz-description"
                      className="input min-h-[120px] w-full rounded-xl border border-border bg-background px-3 py-2 text-sm"
                      rows={4}
                      value={businessForm.description}
                      onChange={(event) => {
                        setBusinessForm((prev) => ({
                          ...prev,
                          description: event.target.value,
                        }));
                        setBusinessMessage("");
                      }}
                    />
                  </div>

                  <p className="m-0 pt-2 text-sm font-semibold text-foreground">
                    {t("pages.settings.visitorInfoSection")}
                  </p>
                  <div className="grid gap-2 sm:grid-cols-2">
                    {visitorFlags.map(({ key, labelKey }) => (
                      <label
                        key={key}
                        className="flex cursor-pointer items-center gap-2 rounded-xl border border-border px-3 py-2.5 text-sm"
                      >
                        <input
                          type="checkbox"
                          checked={Boolean(businessForm[key])}
                          onChange={(event) => {
                            setBusinessForm((prev) => ({
                              ...prev,
                              [key]: event.target.checked,
                            }));
                            setBusinessMessage("");
                          }}
                        />
                        {t(labelKey)}
                      </label>
                    ))}
                  </div>

                  <div className="space-y-2">
                    <Label>{t("pages.settings.fieldPaymentMethods")}</Label>
                    <div className="flex flex-wrap gap-2">
                      {PAYMENT_OPTIONS.map((method) => {
                        const active = businessForm.paymentMethods.includes(method);
                        return (
                          <button
                            key={method}
                            type="button"
                            className={cn(
                              "rounded-full border px-3 py-1.5 text-xs font-medium transition-colors",
                              active
                                ? "border-foreground bg-foreground text-background"
                                : "border-border bg-background text-foreground hover:bg-muted",
                            )}
                            onClick={() => {
                              setBusinessForm((prev) => {
                                const next = active
                                  ? prev.paymentMethods.filter((item) => item !== method)
                                  : [...prev.paymentMethods, method];
                                return {
                                  ...prev,
                                  paymentMethods: next.length ? next : ["Alipay"],
                                };
                              });
                              setBusinessMessage("");
                            }}
                          >
                            {method}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  <div className="rounded-xl border border-border bg-muted/30 px-4 py-3">
                    <p className="m-0 text-sm text-foreground">
                      {t("pages.settings.locationsSection")}
                    </p>
                    <p className="m-0 mt-1 text-sm text-muted-foreground">
                      {t("pages.settings.locationsHint")}
                    </p>
                    <Link href="/locations" className={cn(outlineLinkClass, "mt-3")}>
                      {t("pages.settings.manageLocations")}
                    </Link>
                  </div>
                  {businessMessage ? (
                    <p
                      className={cn(
                        "m-0 text-sm",
                        saveBusiness.isError
                          ? "text-destructive"
                          : "text-muted-foreground",
                      )}
                    >
                      {businessMessage}
                    </p>
                  ) : null}
                  <Button
                    type="submit"
                    className="h-10 w-auto rounded-xl"
                    disabled={!businessDirty || saveBusiness.isPending || !canEditBusiness}
                  >
                    {saveBusiness.isPending ? t("common.saving") : t("common.saveShort")}
                  </Button>
                </form>
              ) : null}
            </Card>
            <Card className="h-fit rounded-2xl border-border p-5 shadow-sm xl:sticky xl:top-4">
              <AppBusinessPreview model={previewModel} />
            </Card>
            </div>
          ) : null}

          {section === "team" ? (
            <Card className="space-y-3 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">{t("pages.settings.team")}</h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.teamHint")}
                </p>
              </div>
              <Link href="/staff" className={cn(outlineLinkClass, "h-10")}>
                {t("pages.settings.manageTeam")}
              </Link>
            </Card>
          ) : null}

          {section === "notifications" ? (
            <Card className="space-y-3 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.notifications")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.notificationsComingSoon")}
                </p>
              </div>
            </Card>
          ) : null}

          {section === "security" ? (
            <Card className="space-y-4 rounded-2xl border-border p-5 shadow-sm">
              <div>
                <h2 className="m-0 text-lg font-semibold">
                  {t("pages.settings.security")}
                </h2>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.securityHint")}
                </p>
              </div>
              <div className="rounded-xl border border-border px-4 py-3">
                <p className="m-0 text-sm font-medium text-foreground">
                  {t("pages.settings.changePassword")}
                </p>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.changePasswordHint")}
                </p>
                <Link
                  href="/forgot-password"
                  className={cn(outlineLinkClass, "mt-3")}
                >
                  {t("pages.settings.changePassword")}
                </Link>
              </div>
              <div className="rounded-xl border border-border px-4 py-3">
                <p className="m-0 text-sm font-medium text-foreground">
                  {t("common.signOut")}
                </p>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.signOutHint")}
                </p>
                <Button
                  type="button"
                  variant="outline"
                  className="mt-3 h-9 w-auto gap-2 rounded-xl"
                  onClick={() => void auth.signOut()}
                >
                  <LogOut className="h-4 w-4" aria-hidden />
                  {t("common.signOut")}
                </Button>
              </div>
              <div className="rounded-xl border border-destructive/30 bg-destructive/5 px-4 py-3">
                <p className="m-0 text-sm font-medium text-foreground">
                  {t("pages.settings.deleteAccount")}
                </p>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {t("pages.settings.deleteAccountHint")}
                </p>
                {deleteError ? (
                  <p className="m-0 mt-2 text-sm text-destructive">{deleteError}</p>
                ) : null}
                <Button
                  type="button"
                  variant="outline"
                  className="mt-3 h-9 w-auto gap-2 rounded-xl border-destructive/40 text-destructive hover:bg-destructive/10"
                  onClick={() => {
                    setDeleteError("");
                    setDeleteOpen(true);
                  }}
                >
                  <Trash2 className="h-4 w-4" aria-hidden />
                  {t("pages.settings.deleteAccount")}
                </Button>
              </div>
            </Card>
          ) : null}
        </div>
      </div>

      <ConfirmActionDialog
        open={deleteOpen}
        onClose={() => {
          if (deleting) return;
          setDeleteOpen(false);
        }}
        onConfirm={() => {
          void (async () => {
            setDeleting(true);
            setDeleteError("");
            try {
              await auth.deleteAccount();
            } catch (error) {
              setDeleteError(authErrorMessage(error));
              setDeleting(false);
              setDeleteOpen(false);
            }
          })();
        }}
        title={t("pages.settings.deleteAccountConfirmTitle")}
        description={t("pages.settings.deleteAccountConfirmBody")}
        confirmLabel={
          deleting
            ? t("pages.settings.deletingAccount")
            : t("pages.settings.deleteAccountConfirm")
        }
        busy={deleting}
        destructive
      />
    </div>
  );
}
