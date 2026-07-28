export type AppLocale = "ru" | "en" | "zh-Hans";

export const APP_LOCALES: AppLocale[] = ["ru", "en", "zh-Hans"];

export const LOCALE_STORAGE_KEY = "ateno.locale";

export const LOCALE_LABELS: Record<AppLocale, string> = {
  ru: "Русский",
  en: "English",
  "zh-Hans": "中文",
};

export function isAppLocale(value: unknown): value is AppLocale {
  return value === "ru" || value === "en" || value === "zh-Hans";
}

export function browserLocale(): AppLocale {
  if (typeof navigator === "undefined") return "en";
  const languages = navigator.languages?.length
    ? navigator.languages
    : [navigator.language];
  for (const raw of languages) {
    const lower = raw.toLowerCase();
    if (lower.startsWith("ru")) return "ru";
    if (lower.startsWith("zh")) return "zh-Hans";
    if (lower.startsWith("en")) return "en";
  }
  return "en";
}

export function intlLocale(locale: AppLocale): string {
  switch (locale) {
    case "ru":
      return "ru-RU";
    case "zh-Hans":
      return "zh-CN";
    default:
      return "en-US";
  }
}

export function htmlLang(locale: AppLocale): string {
  return locale === "zh-Hans" ? "zh-CN" : locale;
}
