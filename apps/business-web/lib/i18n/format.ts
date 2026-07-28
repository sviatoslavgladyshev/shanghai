import { enUS, ru, zhCN } from "date-fns/locale";
import type { Locale as DateFnsLocale } from "date-fns";
import type { AppLocale } from "./types";
import { intlLocale } from "./types";

export function dateFnsLocale(locale: AppLocale): DateFnsLocale {
  switch (locale) {
    case "ru":
      return ru;
    case "zh-Hans":
      return zhCN;
    default:
      return enUS;
  }
}

export function formatMoney(
  minor: number | null | undefined,
  currency = "CNY",
  locale: AppLocale = "en",
): string {
  if (minor == null || Number.isNaN(Number(minor))) return "—";
  try {
    return new Intl.NumberFormat(intlLocale(locale), {
      style: "currency",
      currency: currency || "CNY",
      maximumFractionDigits: Number(minor) % 100 === 0 ? 0 : 2,
    }).format(Number(minor) / 100);
  } catch {
    return `${(Number(minor) / 100).toFixed(2)} ${currency}`;
  }
}
