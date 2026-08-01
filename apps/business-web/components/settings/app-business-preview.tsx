"use client";

import { Smartphone } from "lucide-react";
import { useT } from "@/lib/i18n";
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
  locale?: "ru" | "en" | "zh";
};

function pickName(
  model: AppBusinessPreviewModel,
  fallback: string,
) {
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

function reqRow(label: string, value: boolean, yes: string, no: string) {
  return (
    <div className="flex items-center justify-between gap-2 text-[11px]">
      <span className="text-neutral-700">{label}</span>
      <span className={value ? "font-semibold text-emerald-600" : "text-neutral-400"}>
        {value ? yes : no}
      </span>
    </div>
  );
}

/** Phone-frame mock of the consumer Flutter business detail screen. */
export function AppBusinessPreview({
  model,
  className,
}: {
  model: AppBusinessPreviewModel;
  className?: string;
}) {
  const t = useT();
  const fallbackName = t("pages.settings.appPreviewFallbackName");
  const primary = pickName(model, fallbackName);
  const secondary = pickSecondary(model, primary);
  const addressZh = model.addressZh.trim() || model.address.trim();
  const addressAlt =
    model.address.trim() && model.address.trim() !== addressZh
      ? model.address.trim()
      : null;
  const messengers = [
    model.whatsappNumber.trim() ? "WhatsApp" : null,
    model.telegramHandle.trim() ? "Telegram" : null,
    model.wechatId.trim() ? "WeChat" : null,
  ].filter(Boolean) as string[];
  const yes = t("pages.settings.appPreviewYes");
  const no = t("pages.settings.appPreviewNo");
  const actions = [
    t("pages.settings.appPreviewBook"),
    t("pages.settings.appPreviewMessage"),
    model.phone.trim() ? t("pages.settings.appPreviewCall") : null,
    t("pages.settings.appPreviewCoupons"),
  ].filter(Boolean) as string[];

  return (
    <div
      className={cn("space-y-3", className)}
      data-tour="app-preview"
    >
      <div className="flex items-center gap-2 text-sm font-medium text-foreground">
        <Smartphone className="h-4 w-4" aria-hidden />
        {t("pages.settings.appPreviewTitle")}
      </div>
      <div className="mx-auto w-full max-w-[320px] rounded-[2rem] border border-neutral-300 bg-neutral-950 p-2 shadow-xl">
        <div className="overflow-hidden rounded-[1.6rem] bg-[#f4f5f7]">
          <div className="flex items-center gap-2 border-b border-black/5 bg-white/80 px-3 py-2.5 backdrop-blur">
            <div className="flex h-7 w-7 items-center justify-center rounded-full bg-white shadow-sm">
              <span className="text-sm text-neutral-600">‹</span>
            </div>
            <p className="m-0 truncate text-sm font-semibold text-neutral-900">
              {model.category.trim() || fallbackName}
            </p>
          </div>
          <div className="max-h-[560px] space-y-3 overflow-y-auto px-3 pb-16 pt-3">
            <div className="relative mb-6">
              <div className="h-28 overflow-hidden rounded-2xl bg-gradient-to-br from-teal-700 to-emerald-500">
                {model.bannerUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={model.bannerUrl}
                    alt=""
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <div className="flex h-full items-center justify-center text-3xl text-white/90">
                    ⌂
                  </div>
                )}
              </div>
              <div className="absolute -bottom-5 left-3 h-14 w-14 overflow-hidden rounded-2xl border-2 border-white bg-white shadow-md">
                {model.logoUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={model.logoUrl}
                    alt=""
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <div className="flex h-full items-center justify-center bg-gradient-to-br from-teal-600 to-emerald-400 text-sm font-bold text-white">
                    {(primary.trim().slice(0, 1) || "A").toUpperCase()}
                  </div>
                )}
              </div>
            </div>
            <div>
              <h3 className="m-0 text-[17px] font-bold leading-tight text-neutral-950">
                {primary}
              </h3>
              {secondary ? (
                <p className="m-0 mt-1 text-xs text-neutral-500">{secondary}</p>
              ) : null}
              <p className="m-0 mt-2 text-[11px] font-medium text-emerald-600">
                ★ 0.0 · 0 · ♥ 0 · {model.priceRange || "¥¥"} ·{" "}
                {t("pages.settings.appPreviewOpen")}
              </p>
            </div>
            {model.description.trim() ? (
              <p className="m-0 text-xs leading-relaxed text-neutral-700">
                {model.description.trim()}
              </p>
            ) : (
              <p className="m-0 text-xs text-neutral-400">
                {t("pages.settings.appPreviewNoDescription")}
              </p>
            )}
            <div className="grid grid-cols-2 gap-1.5">
              {actions.map((label) => (
                <div
                  key={label}
                  className="rounded-xl bg-white px-2 py-2 text-center text-[11px] font-semibold text-neutral-800 shadow-sm"
                >
                  {label}
                </div>
              ))}
            </div>
            {messengers.length > 0 ? (
              <div className="space-y-1.5">
                <p className="m-0 text-[11px] font-semibold text-neutral-900">
                  {t("pages.settings.appPreviewContact")}
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {messengers.map((label) => (
                    <span
                      key={label}
                      className="rounded-full bg-white px-2.5 py-1 text-[10px] font-medium text-neutral-700 shadow-sm"
                    >
                      {label}
                    </span>
                  ))}
                </div>
              </div>
            ) : null}
            <div className="rounded-2xl bg-white p-3 shadow-sm">
              <p className="m-0 text-[10px] uppercase tracking-wide text-neutral-400">
                {t("pages.settings.appPreviewChineseAddress")}
              </p>
              <p className="m-0 mt-1 text-xs font-semibold text-neutral-900">
                {addressZh || "—"}
              </p>
              {addressAlt ? (
                <p className="m-0 mt-1 text-[11px] text-neutral-500">{addressAlt}</p>
              ) : null}
              {model.metro.trim() ? (
                <p className="m-0 mt-2 text-[11px] text-neutral-500">
                  {t("pages.settings.appPreviewMetro")}: {model.metro.trim()}
                </p>
              ) : null}
              {(model.district.trim() || model.city.trim()) && (
                <p className="m-0 mt-1 text-[11px] text-neutral-400">
                  {[model.district, model.city].filter(Boolean).join(" · ")}
                </p>
              )}
            </div>
            <div className="space-y-1.5 rounded-2xl bg-white p-3 shadow-sm">
              <p className="m-0 text-[11px] font-semibold text-neutral-900">
                {t("pages.settings.appPreviewImportant")}
              </p>
              {reqRow(t("pages.settings.appPreviewPassport"), model.passportRequired, yes, no)}
              {reqRow(
                t("pages.settings.appPreviewChinesePhone"),
                model.chinesePhoneRequired,
                yes,
                no,
              )}
              {reqRow(
                t("pages.settings.appPreviewChineseId"),
                model.chineseIdRequired,
                yes,
                no,
              )}
              {reqRow(t("pages.settings.appPreviewRussian"), model.russianSpeaking, yes, no)}
              {reqRow(t("pages.settings.appPreviewEnglish"), model.englishSpeaking, yes, no)}
              {reqRow(
                t("pages.settings.appPreviewReservation"),
                model.reservationRequired,
                yes,
                no,
              )}
              <div className="pt-1">
                <p className="m-0 text-[10px] text-neutral-400">
                  {t("pages.settings.appPreviewPayment")}
                </p>
                <div className="mt-1 flex flex-wrap gap-1">
                  {(model.paymentMethods.length
                    ? model.paymentMethods
                    : ["Alipay", "WeChat Pay"]
                  ).map((method) => (
                    <span
                      key={method}
                      className="rounded-full bg-neutral-100 px-2 py-0.5 text-[10px] text-neutral-700"
                    >
                      {method}
                    </span>
                  ))}
                </div>
              </div>
            </div>
          </div>
          <div className="border-t border-black/5 bg-white/90 px-3 py-2.5 backdrop-blur">
            <div className="flex items-center gap-2">
              <div className="flex-1 rounded-full bg-neutral-100 py-2 text-center text-[11px] font-semibold text-neutral-800">
                {t("pages.settings.appPreviewDirections")}
              </div>
              <div className="h-9 w-9 rounded-full bg-neutral-100" />
              <div className="h-9 w-9 rounded-full bg-neutral-100" />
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
