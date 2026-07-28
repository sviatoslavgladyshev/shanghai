import { format } from "date-fns";
import { ru } from "date-fns/locale";

export function pickLocalized(
  value: unknown,
  fallback = "",
  preferred: string = "en",
): string {
  if (typeof value === "string") return value || fallback;
  if (!value || typeof value !== "object") return fallback;
  const record = value as Record<string, string>;
  return (
    record[preferred] ||
    record.en ||
    record.ru ||
    record["zh-Hans"] ||
    Object.values(record).find((item) => typeof item === "string" && item) ||
    fallback
  );
}

export function formatCurrencyFromMinorUnits(
  minor: number | null | undefined,
  currency = "CNY",
  locale = "ru-RU",
): string {
  if (minor == null || Number.isNaN(Number(minor))) return "—";
  try {
    return new Intl.NumberFormat(locale, {
      style: "currency",
      currency: currency || "CNY",
      maximumFractionDigits: Number(minor) % 100 === 0 ? 0 : 2,
    }).format(Number(minor) / 100);
  } catch {
    return `${(Number(minor) / 100).toFixed(2)} ${currency}`;
  }
}

export function majorToMinor(major: string | number): number {
  const raw = typeof major === "number" ? major : Number(String(major).replace(",", "."));
  if (!Number.isFinite(raw) || raw < 0) return 0;
  return Math.round(raw * 100);
}

export function minorToMajorInput(minor: number | null | undefined): string {
  if (minor == null) return "";
  const value = Number(minor) / 100;
  return Number.isInteger(value) ? String(value) : value.toFixed(2);
}

export function formatDuration(minutes: number | null | undefined): string {
  if (minutes == null || minutes <= 0) return "—";
  const hours = Math.floor(minutes / 60);
  const mins = minutes % 60;
  if (hours === 0) return `${mins} мин`;
  if (mins === 0) return hours === 1 ? "1 ч" : `${hours} ч`;
  return `${hours} ч ${mins} мин`;
}

const TIMEZONE_LABELS: Record<string, string> = {
  "Asia/Shanghai": "Шанхай (UTC+8)",
  "Asia/Hong_Kong": "Гонконг (UTC+8)",
  "Asia/Macau": "Макао (UTC+8)",
  "Asia/Taipei": "Тайбэй (UTC+8)",
  "Asia/Tokyo": "Токио (UTC+9)",
  "Asia/Singapore": "Сингапур (UTC+8)",
  "Europe/Moscow": "Москва (UTC+3)",
  UTC: "UTC",
};

export function formatTimezone(timezone: string | null | undefined): string {
  if (!timezone) return "—";
  return TIMEZONE_LABELS[timezone] ?? timezone;
}

export const COMMON_TIMEZONES = Object.entries(TIMEZONE_LABELS).map(
  ([value, label]) => ({ value, label }),
);

export function formatCouponType(type: string | null | undefined): string {
  switch ((type ?? "").toUpperCase()) {
    case "PERCENTAGE_DISCOUNT":
      return "Процентная скидка";
    case "FIXED_AMOUNT_DISCOUNT":
      return "Фиксированная скидка";
    case "FREE_ITEM":
      return "Бесплатная позиция";
    case "FREE_SERVICE":
      return "Бесплатная услуга";
    case "BUY_ONE_GET_ONE":
      return "1+1";
    case "FIRST_BOOKING_DISCOUNT":
      return "Скидка на первое бронирование";
    case "NEW_CUSTOMER_DISCOUNT":
      return "Для новых клиентов";
    case "MINIMUM_SPEND_DISCOUNT":
      return "При минимальной сумме";
    case "SERVICE_SPECIFIC_DISCOUNT":
      return "На выбранные услуги";
    case "LOCATION_SPECIFIC_DISCOUNT":
      return "На выбранные локации";
    case "TIME_LIMITED_OFFER":
      return "Ограниченное предложение";
    default:
      return type || "Купон";
  }
}

export function formatCouponStatus(status: string | null | undefined): string {
  switch ((status ?? "").toUpperCase()) {
    case "DRAFT":
      return "Черновик";
    case "SCHEDULED":
      return "Запланирован";
    case "ACTIVE":
      return "Активен";
    case "PAUSED":
      return "Приостановлен";
    case "EXPIRED":
      return "Истёк";
    case "EXHAUSTED":
      return "Исчерпан";
    case "DISABLED":
    case "ARCHIVED":
      return "Архивирован";
    default:
      return status || "—";
  }
}

export function couponStatusTone(
  status: string | null | undefined,
): "neutral" | "success" | "warning" | "danger" | "info" {
  switch ((status ?? "").toUpperCase()) {
    case "ACTIVE":
      return "success";
    case "SCHEDULED":
    case "DRAFT":
      return "info";
    case "PAUSED":
      return "warning";
    case "EXPIRED":
    case "EXHAUSTED":
    case "DISABLED":
      return "danger";
    default:
      return "neutral";
  }
}

export function formatActiveStatus(active: boolean | null | undefined): string {
  return active ? "Активен" : "Неактивен";
}

export function formatDateRange(
  startsAt?: string | null,
  expiresAt?: string | null,
): string {
  if (!startsAt && !expiresAt) return "—";
  const start = startsAt
    ? format(new Date(startsAt), "d MMM yyyy", { locale: ru })
    : "…";
  const end = expiresAt
    ? format(new Date(expiresAt), "d MMM yyyy", { locale: ru })
    : "…";
  return `${start} — ${end}`;
}

export function formatCatalogKind(kind: string | null | undefined): string {
  switch ((kind ?? "").toUpperCase()) {
    case "MENU":
      return "Меню";
    case "PRODUCTS":
      return "Товары";
    case "TREATMENTS":
      return "Процедуры";
    case "SERVICES_LIST":
      return "Список услуг";
    case "CUSTOM":
      return "Свой каталог";
    default:
      return kind || "Каталог";
  }
}

export function formatCatalogStatus(status: string | null | undefined): string {
  switch ((status ?? "").toUpperCase()) {
    case "DRAFT":
      return "Черновик";
    case "PUBLISHED":
      return "Опубликован";
    case "ARCHIVED":
      return "Архивирован";
    default:
      return status || "—";
  }
}

export function couponBenefitLabel(coupon: {
  type?: string;
  discount_percentage?: number | string | null;
  discountPercentage?: number | string | null;
  discount_minor?: number | null;
  discountMinor?: number | null;
  currency?: string | null;
}): string {
  const type = (coupon.type ?? "").toUpperCase();
  const pct = Number(coupon.discount_percentage ?? coupon.discountPercentage ?? 0);
  const minor = Number(coupon.discount_minor ?? coupon.discountMinor ?? 0);
  if (type.includes("PERCENTAGE") || pct > 0) return `−${pct}%`;
  if (minor > 0) return `−${formatCurrencyFromMinorUnits(minor, coupon.currency ?? "CNY")}`;
  return formatCouponType(type);
}
