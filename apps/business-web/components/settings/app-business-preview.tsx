"use client";

import { useMemo, useState, type ReactNode } from "react";
import {
  Bookmark,
  ChevronLeft,
  Heart,
  MessageCircle,
  Phone,
  Smartphone,
  Ticket,
} from "lucide-react";
import { useT } from "@/lib/i18n";
import { paymentIconSrc } from "@/lib/payment-methods";
import {
  metroLineColor,
  resolveMetroLines,
} from "@/lib/metro-lines";
import { cn } from "@/lib/utils";

export type AppBusinessPreviewModel = {
  name: string;
  nameZh: string;
  nameEn: string;
  category: string;
  description: string;
  city: string;
  district: string;
  address: string;
  addressZh: string;
  metro: string;
  phone: string;
  telegramHandle: string;
  whatsappNumber: string;
  wechatId: string;
  priceRange: string;
  russianSpeaking: boolean;
  englishSpeaking: boolean;
  passportRequired: boolean;
  chinesePhoneRequired: boolean;
  chineseIdRequired: boolean;
  reservationRequired: boolean;
  paymentMethods: string[];
  logoUrl?: string | null;
  bannerUrl?: string | null;
  bannerUrls?: string[];
  metroLines?: number[];
  locale?: "ru" | "en" | "zh";
  locationName?: string | null;
  locationAddress?: string | null;
};

const F = {
  bg: "#FFFFFF",
  surfaceAlt: "#F2F4F8",
  border: "#E2E8F0",
  text: "#000000",
  textSecondary: "#64748B",
  textMuted: "#94A3B8",
  success: "#16A34A",
  glass: "rgba(255,255,255,0.84)",
} as const;

function pickName(model: AppBusinessPreviewModel, fallback: string) {
  const locale = model.locale ?? "ru";
  if (locale === "zh") return model.nameZh.trim() || model.name.trim() || fallback;
  if (locale === "en") return model.nameEn.trim() || model.name.trim() || fallback;
  return model.name.trim() || fallback;
}

function pickSecondary(model: AppBusinessPreviewModel, primary: string) {
  for (const candidate of [model.nameZh, model.nameEn, model.name]) {
    const value = candidate.trim();
    if (value && value !== primary) return value;
  }
  return null;
}

function TelegramGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} aria-hidden fill="currentColor">
      <path d="M21.8 4.3c.3-.1.6.1.6.4l-2.4 14.1c-.1.5-.5.7-.9.5l-4.7-2.3-2.5 2.4c-.3.3-.7.1-.8-.3l-.4-4.9L19.2 6c.2-.2 0-.3-.2-.2L7.1 12.8 2.4 11.3c-.5-.2-.5-.8.1-1l19.3-6z" />
    </svg>
  );
}

function WhatsAppGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} aria-hidden fill="currentColor">
      <path d="M12 2.1A9.9 9.9 0 0 0 3.4 17.1L2 22l5-1.3A9.9 9.9 0 1 0 12 2.1zm0 18.1a8.1 8.1 0 0 1-4.1-1.1l-.3-.2-3 .8.8-2.9-.2-.3a8.2 8.2 0 1 1 6.8 3.7zm4.5-6.1c-.2-.1-1.4-.7-1.6-.8-.2-.1-.4-.1-.5.1-.2.2-.6.8-.7.9-.1.2-.3.2-.5.1-.2-.1-.9-.3-1.8-1.1-.7-.6-1.1-1.3-1.2-1.5-.1-.2 0-.3.1-.4l.4-.4c.1-.1.2-.3.2-.4.1-.1 0-.3 0-.4 0-.1-.5-1.3-.7-1.7-.2-.5-.4-.4-.5-.4h-.5c-.2 0-.4.1-.6.3-.2.2-.8.8-.8 1.9s.8 2.2.9 2.3c.1.2 1.6 2.5 3.9 3.4.5.2 1 .4 1.3.5.6.2 1.1.1 1.5.1.5-.1 1.4-.6 1.6-1.1.2-.5.2-1 .1-1.1-.1-.1-.3-.2-.5-.3z" />
    </svg>
  );
}

function WeChatGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} aria-hidden fill="currentColor">
      <path d="M8.7 3.6C4.7 3.6 1.5 6.3 1.5 9.6c0 1.9 1.1 3.6 2.8 4.7l-.7 2.1 2.4-1.2c.7.2 1.4.3 2.1.3.2 0 .5 0 .7-.1-.2-.5-.3-1-.3-1.6 0-3.3 3.1-6 6.9-6 .2 0 .4 0 .6.1C15.2 5.2 12.3 3.6 8.7 3.6zm-2.2 3a.9.9 0 1 1 0 1.8.9.9 0 0 1 0-1.8zm4.4 0a.9.9 0 1 1 0 1.8.9.9 0 0 1 0-1.8zM15.4 9c-3.2 0-5.8 2.2-5.8 4.9s2.6 4.9 5.8 4.9c.5 0 1.1-.1 1.6-.2l2 .9-.5-1.7c1.3-.9 2.1-2.3 2.1-3.9 0-2.7-2.6-4.9-5.2-4.9zm-1.8 3a.7.7 0 1 1 0 1.4.7.7 0 0 1 0-1.4zm3.5 0a.7.7 0 1 1 0 1.4.7.7 0 0 1 0-1.4z" />
    </svg>
  );
}

function HeaderCircle({ children, label }: { children: ReactNode; label: string }) {
  return (
    <div
      className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-full border text-neutral-900"
      style={{ background: F.glass, borderColor: F.border }}
      aria-label={label}
    >
      {children}
    </div>
  );
}

function Glass({
  className,
  children,
  radius = 28,
}: {
  className?: string;
  children: ReactNode;
  radius?: number;
}) {
  return (
    <div
      className={cn("border shadow-sm", className)}
      style={{
        background: F.glass,
        borderColor: "rgba(226,232,240,0.9)",
        borderRadius: radius,
        backdropFilter: "blur(10px)",
      }}
    >
      {children}
    </div>
  );
}

function GlassAction({
  label,
  icon,
  className,
  onClick,
}: {
  label: string;
  icon?: ReactNode;
  className?: string;
  onClick?: () => void;
}) {
  const Comp = onClick ? "button" : "div";
  return (
    <Comp
      type={onClick ? "button" : undefined}
      onClick={onClick}
      className={cn(
        "flex flex-1 items-center justify-center gap-1.5 border px-2 py-3 text-center shadow-sm",
        onClick && "cursor-pointer",
        className,
      )}
      style={{
        background: F.glass,
        borderColor: "rgba(226,232,240,0.9)",
        borderRadius: 28,
        backdropFilter: "blur(10px)",
      }}
    >
      {icon ? (
        <span className="inline-flex size-3.5 shrink-0 items-center justify-center text-neutral-800 [&_svg]:size-3.5">
          {icon}
        </span>
      ) : null}
      <span className="truncate text-[11px] font-semibold text-neutral-900">{label}</span>
    </Comp>
  );
}

function ContactChip({
  label,
  icon,
  className,
}: {
  label: string;
  icon: ReactNode;
  className?: string;
}) {
  return (
    <Glass className={cn("inline-flex items-center gap-1.5 px-3 py-2.5", className)} radius={28}>
      <span className="inline-flex size-3.5 shrink-0 items-center justify-center [&_svg]:size-3.5">
        {icon}
      </span>
      <span className="text-[11px] font-semibold text-neutral-900">{label}</span>
    </Glass>
  );
}

function RequirementRow({
  label,
  value,
  yes,
  no,
}: {
  label: string;
  value: boolean;
  yes: string;
  no: string;
}) {
  return (
    <div className="flex items-center gap-2 py-1">
      <span
        className={cn(
          "inline-flex h-[19px] w-[19px] shrink-0 items-center justify-center text-[12px]",
          value ? "text-[#16A34A]" : "text-[#94A3B8]",
        )}
        aria-hidden
      >
        {value ? "✓" : "✕"}
      </span>
      <span className="min-w-0 flex-1 text-[12px] text-neutral-900">{label}</span>
      <span className="text-[11px] font-medium text-neutral-800">
        {value ? yes : no}
      </span>
    </div>
  );
}

function PaymentIconPill({ method }: { method: string }) {
  const icon = paymentIconSrc(method);
  const lower = method.toLowerCase();
  const isAlipay = lower.includes("alipay");
  const isCash = lower.includes("cash") || lower.includes("налич");
  const isCardBrand =
    lower.includes("visa") ||
    lower.includes("master") ||
    lower.includes("union") ||
    lower.includes("amex") ||
    lower.includes("american");

  return (
    <span
      title={method}
      aria-label={method}
      className="inline-flex items-center justify-center rounded-full border px-3 py-2"
      style={{
        background: "rgba(242,244,248,0.92)",
        borderColor: "rgba(226,232,240,0.7)",
      }}
    >
      {icon ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          src={icon}
          alt={method}
          className={cn(
            "object-contain",
            isAlipay
              ? "h-[21px] w-[21px]"
              : isCardBrand
                ? "h-[18px] w-auto max-w-[28px]"
                : "h-[21px] w-[21px]",
          )}
        />
      ) : isCash ? (
        <span className="text-[13px] font-semibold text-[#16A34A]">¥</span>
      ) : (
        <span className="text-[11px] font-medium text-neutral-500">
          {method.slice(0, 1)}
        </span>
      )}
    </span>
  );
}

function MetroLineBadges({
  station,
  metroLines,
}: {
  station: string;
  metroLines?: number[];
}) {
  const lines =
    metroLines && metroLines.length > 0
      ? metroLines
      : resolveMetroLines(station);
  if (lines.length === 0) return null;
  return (
    <span className="inline-flex items-center gap-1">
      {lines.map((line) => {
        const bg = metroLineColor(line);
        const darkText = line === 3 || line === 10 || line === 16;
        return (
          <span
            key={line}
            title={`Line ${line}`}
            className={cn(
              "inline-flex h-5 min-w-5 items-center justify-center rounded-full px-1 text-[10px] font-bold shadow-sm",
              darkText ? "text-neutral-900" : "text-white",
            )}
            style={{ backgroundColor: bg }}
          >
            {line}
          </span>
        );
      })}
    </span>
  );
}

function sanitizeMetroLabel(raw: string): string {
  let s = raw.trim();
  if (!s) return "";
  s = s
    .replace(/\s*\d*\s*Exit\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/\s*号口\s*步行\s*\d+\s*米/gu, "")
    .replace(/\s{2,}/g, " ")
    .trim();
  const station = s.match(/^(.+?(?:Metro Station|Station))/i);
  if (station) return station[1].trim();
  return s;
}

/** Phone-frame mock that mirrors Flutter `BusinessDetailScreen` (light theme). */
export function AppBusinessPreview({
  model,
  className,
}: {
  model: AppBusinessPreviewModel;
  className?: string;
}) {
  const t = useT();
  const [contactOpen, setContactOpen] = useState(false);
  const [bannerIndex, setBannerIndex] = useState(0);
  const fallbackName = t("pages.settings.appPreviewFallbackName");
  const primary = pickName(model, fallbackName);
  const secondary = pickSecondary(model, primary);
  const bannerUrls = useMemo(() => {
    const fromList = (model.bannerUrls ?? []).filter(Boolean);
    if (fromList.length > 0) return fromList;
    return model.bannerUrl ? [model.bannerUrl] : [];
  }, [model.bannerUrls, model.bannerUrl]);
  const safeBannerIndex =
    bannerUrls.length === 0 ? 0 : Math.min(bannerIndex, bannerUrls.length - 1);
  const activeBannerUrl = bannerUrls[safeBannerIndex] ?? null;
  const chineseAddress = model.addressZh.trim() || model.address.trim() || "—";
  const englishAddress =
    model.addressZh.trim() &&
    model.address.trim() &&
    model.address.trim() !== model.addressZh.trim() &&
    !/[\u4e00-\u9fff]/.test(model.address)
      ? model.address.trim()
      : null;
  const metro = sanitizeMetroLabel(model.metro);
  const contactChannels = useMemo(() => {
    const items: Array<{ id: string; label: string; icon: ReactNode; tone: string }> =
      [];
    if (model.phone.trim()) {
      items.push({
        id: "phone",
        label: t("pages.settings.appPreviewCall"),
        icon: <Phone className="text-sky-700" />,
        tone: "text-sky-800",
      });
    }
    if (model.whatsappNumber.trim()) {
      items.push({
        id: "whatsapp",
        label: "WhatsApp",
        icon: <WhatsAppGlyph className="text-emerald-600" />,
        tone: "text-emerald-800",
      });
    }
    if (model.telegramHandle.trim()) {
      items.push({
        id: "telegram",
        label: "Telegram",
        icon: <TelegramGlyph className="text-sky-600" />,
        tone: "text-sky-700",
      });
    }
    if (model.wechatId.trim()) {
      items.push({
        id: "wechat",
        label: "WeChat",
        icon: <WeChatGlyph className="text-green-700" />,
        tone: "text-green-800",
      });
    }
    return items;
  }, [
    model.phone,
    model.whatsappNumber,
    model.telegramHandle,
    model.wechatId,
    t,
  ]);
  const yes = t("pages.settings.appPreviewYes");
  const no = t("pages.settings.appPreviewNo");
  const payments = model.paymentMethods.length
    ? model.paymentMethods
    : ["Alipay", "WeChat Pay"];

  return (
    <div className={cn("space-y-3", className)} data-tour="app-preview">
      <div className="flex items-center gap-2 text-sm font-medium text-foreground">
        <Smartphone className="h-4 w-4" aria-hidden />
        {t("pages.settings.appPreviewTitle")}
      </div>

      <div className="mx-auto w-full max-w-[320px] rounded-[2rem] border border-neutral-300 bg-neutral-950 p-2 shadow-xl">
        <div
          className="relative overflow-hidden rounded-[1.6rem]"
          style={{ background: F.bg }}
        >
          {/* Header: back + category + like/save */}
          <div className="flex items-center gap-2 px-3 py-2.5">
            <HeaderCircle label="Back">
              <ChevronLeft className="size-4 stroke-[2.5] text-neutral-900" />
            </HeaderCircle>
            <p
              className="m-0 min-w-0 flex-1 truncate text-[15px] font-semibold"
              style={{ color: F.text }}
            >
              {model.category.trim() || fallbackName}
            </p>
            <HeaderCircle label="Like">
              <Heart className="size-3.5 stroke-[2.25] text-neutral-900" />
            </HeaderCircle>
            <HeaderCircle label="Save">
              <Bookmark className="size-3.5 stroke-[2.25] text-neutral-900" />
            </HeaderCircle>
          </div>

          <div className="max-h-[620px] overflow-y-auto px-4 pb-20 pt-1">
            <div className="relative mb-9">
              <div
                className="relative h-[148px] w-full overflow-hidden"
                style={{ borderRadius: 22, background: F.surfaceAlt }}
              >
                {activeBannerUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={activeBannerUrl}
                    alt=""
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <div
                    className="flex h-full items-center justify-center text-3xl"
                    style={{ color: F.textMuted }}
                  >
                    ⌂
                  </div>
                )}
                {bannerUrls.length > 1 ? (
                  <div className="absolute bottom-2.5 left-1/2 flex -translate-x-1/2 gap-1.5">
                    {bannerUrls.map((url, index) => (
                      <button
                        key={`${url}-${index}`}
                        type="button"
                        aria-label={`Banner ${index + 1}`}
                        className={cn(
                          "h-1.5 rounded-full transition-all",
                          index === safeBannerIndex
                            ? "w-3.5 bg-white shadow-sm"
                            : "w-1.5 bg-white/55",
                        )}
                        onClick={() => setBannerIndex(index)}
                      />
                    ))}
                  </div>
                ) : null}
              </div>
              <div
                className="absolute -bottom-7 left-4 h-[52px] w-[52px] overflow-hidden border-[3px] shadow-md ring-2 ring-white"
                style={{
                  borderRadius: 14,
                  borderColor: "#FFFFFF",
                  outline: "1px solid rgba(0,0,0,0.18)",
                  background: F.surfaceAlt,
                }}
              >
                {model.logoUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={model.logoUrl}
                    alt=""
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <div
                    className="flex h-full items-center justify-center text-sm font-bold"
                    style={{ color: F.text }}
                  >
                    {(primary.trim().slice(0, 1) || "A").toUpperCase()}
                  </div>
                )}
              </div>
            </div>

            <h3
              className="m-0 text-[20px] font-bold leading-tight tracking-tight"
              style={{ color: F.text }}
            >
              {primary}
            </h3>
            {secondary ? (
              <p className="m-0 mt-1 text-[12px]" style={{ color: F.textSecondary }}>
                {secondary}
              </p>
            ) : null}

            <p className="m-0 mt-3 text-[12px] font-medium" style={{ color: F.success }}>
              ★ 0.0 · 0 · ♥ 0 · {t("pages.settings.appPreviewOpen")}
            </p>

            {model.description.trim() ? (
              <p className="m-0 mt-4 text-[13px] leading-relaxed" style={{ color: F.text }}>
                {model.description.trim()}
              </p>
            ) : (
              <p className="m-0 mt-4 text-[13px]" style={{ color: F.textMuted }}>
                {t("pages.settings.appPreviewNoDescription")}
              </p>
            )}

            {/* Contact (dropdown) + Coupons — mirrors Flutter */}
            <div className="mt-5 space-y-2">
              <div className="flex gap-2">
                <GlassAction
                  label={t("pages.settings.appPreviewContact")}
                  icon={<Phone />}
                  onClick={() => setContactOpen((open) => !open)}
                />
                <GlassAction
                  label={t("pages.settings.appPreviewCoupons")}
                  icon={<Ticket />}
                />
              </div>
              {contactOpen && contactChannels.length > 0 ? (
                <div className="flex flex-wrap gap-2">
                  {contactChannels.map((channel) => (
                    <ContactChip
                      key={channel.id}
                      label={channel.label}
                      icon={channel.icon}
                      className={channel.tone}
                    />
                  ))}
                </div>
              ) : null}
              {contactOpen && contactChannels.length === 0 ? (
                <p className="m-0 text-[11px]" style={{ color: F.textMuted }}>
                  {t("pages.settings.appPreviewNoContacts")}
                </p>
              ) : null}
            </div>

            <Glass className="mt-5 p-4" radius={30}>
              <div className="flex items-center justify-between gap-2">
                <p className="m-0 text-[11px]" style={{ color: F.textSecondary }}>
                  {t("pages.settings.appPreviewChineseAddress")}
                </p>
                <span className="text-[14px]" style={{ color: F.text }} aria-hidden>
                  ⌖
                </span>
              </div>
              <p
                className="m-0 mt-1.5 text-[14px] font-semibold leading-snug"
                style={{ color: F.text }}
              >
                {chineseAddress}
              </p>
              {englishAddress ? (
                <p className="m-0 mt-1.5 text-[12px] leading-snug" style={{ color: F.text }}>
                  {englishAddress}
                </p>
              ) : null}
              {metro ? (
                <div className="mt-2.5 flex flex-wrap items-center gap-2">
                  <p className="m-0 text-[11px] leading-5" style={{ color: F.textSecondary }}>
                    {t("pages.settings.appPreviewMetro")}: {metro}
                  </p>
                  <MetroLineBadges
                    station={metro}
                    metroLines={model.metroLines}
                  />
                </div>
              ) : null}
              <div className="mt-3 flex gap-2">
                <GlassAction label={t("pages.settings.appPreviewCopyAddress")} />
                <GlassAction label={t("pages.settings.appPreviewShowDriver")} />
              </div>
              <p className="m-0 mt-2.5 text-[11px]" style={{ color: F.text }}>
                {t("pages.settings.appPreviewTapAddressMap")}
              </p>
            </Glass>

            <p className="m-0 mt-5 text-[15px] font-semibold" style={{ color: F.text }}>
              {t("pages.settings.appPreviewImportant")}
            </p>
            <Glass className="mt-3 p-4" radius={30}>
              <RequirementRow
                label={t("pages.settings.appPreviewPassport")}
                value={model.passportRequired}
                yes={yes}
                no={no}
              />
              <RequirementRow
                label={t("pages.settings.appPreviewChinesePhone")}
                value={model.chinesePhoneRequired}
                yes={yes}
                no={no}
              />
              <RequirementRow
                label={t("pages.settings.appPreviewChineseId")}
                value={model.chineseIdRequired}
                yes={yes}
                no={no}
              />
              <RequirementRow
                label={t("pages.settings.appPreviewRussian")}
                value={model.russianSpeaking}
                yes={yes}
                no={no}
              />
              <RequirementRow
                label={t("pages.settings.appPreviewEnglish")}
                value={model.englishSpeaking}
                yes={yes}
                no={no}
              />
              <RequirementRow
                label={t("pages.settings.appPreviewReservation")}
                value={model.reservationRequired}
                yes={yes}
                no={no}
              />
              <p className="m-0 mt-2 text-[12px] font-medium" style={{ color: F.text }}>
                {t("pages.settings.appPreviewPayment")}
              </p>
              <div className="mt-2.5 flex flex-wrap gap-2">
                {payments.map((method) => (
                  <PaymentIconPill key={method} method={method} />
                ))}
              </div>
            </Glass>
          </div>

          {/* Footer: Book + Message */}
          <div
            className="absolute inset-x-0 bottom-0 border-t px-3 py-2.5"
            style={{
              background: "rgba(255,255,255,0.92)",
              borderColor: "rgba(0,0,0,0.05)",
              backdropFilter: "blur(12px)",
            }}
          >
            <div className="flex items-center gap-2">
              <GlassAction label={t("pages.settings.appPreviewBook")} />
              <GlassAction
                label={t("pages.settings.appPreviewMessage")}
                icon={<MessageCircle />}
              />
            </div>
          </div>
        </div>
      </div>

      <p className="m-0 text-center text-xs text-muted-foreground">
        {t("pages.settings.appPreviewHint")}
      </p>
    </div>
  );
}
