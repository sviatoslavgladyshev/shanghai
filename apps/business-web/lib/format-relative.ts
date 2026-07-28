import {
  differenceInMinutes,
  format,
  isSameDay,
  isYesterday,
  subDays,
} from "date-fns";
import { dateFnsLocale } from "@/lib/i18n/format";
import { catalogs, getMessage } from "@/lib/i18n/messages";
import type { AppLocale } from "@/lib/i18n/types";

/** Human-readable relative timestamps for notifications and message lists. */
export function formatRelative(
  value: string | Date,
  locale: AppLocale = "en",
): string {
  const date = typeof value === "string" ? new Date(value) : value;
  if (Number.isNaN(date.getTime())) return "—";

  const now = new Date();
  const minutes = differenceInMinutes(now, date);
  const messages = catalogs[locale];

  if (minutes < 1) return getMessage(messages, "time.justNow");
  if (minutes < 60) {
    return getMessage(messages, "time.minutesAgo", { n: minutes });
  }

  const clock = format(date, "HH:mm");
  if (isSameDay(date, now)) {
    return getMessage(messages, "time.todayAt", { time: clock });
  }
  if (isYesterday(date) || isSameDay(date, subDays(now, 1))) {
    return getMessage(messages, "time.yesterdayAt", { time: clock });
  }

  return format(date, "d MMMM, HH:mm", { locale: dateFnsLocale(locale) });
}

/** @deprecated Use `formatRelative(value, locale)` */
export function formatRelativeRu(value: string | Date): string {
  return formatRelative(value, "ru");
}

export function formatListTime(
  value: string | Date,
  locale: AppLocale = "en",
): string {
  const date = typeof value === "string" ? new Date(value) : value;
  if (Number.isNaN(date.getTime())) return "";
  const now = new Date();
  if (isSameDay(date, now)) return format(date, "HH:mm");
  return format(date, "d MMM", { locale: dateFnsLocale(locale) });
}

export function guestCapacityLabel(
  capacity: number,
  locale: AppLocale = "en",
): string {
  if (locale === "ru") {
    const n = Math.abs(capacity) % 100;
    const n1 = n % 10;
    if (n > 10 && n < 20) return `${capacity} гостей`;
    if (n1 === 1) return `${capacity} гость`;
    if (n1 >= 2 && n1 <= 4) return `${capacity} гостя`;
    return `${capacity} гостей`;
  }
  return getMessage(catalogs[locale], "plurals.guests", { n: capacity });
}

export function bookingsCountLabel(
  count: number,
  locale: AppLocale = "en",
): string {
  if (locale === "ru") {
    const n = Math.abs(count) % 100;
    const n1 = n % 10;
    if (n > 10 && n < 20) return `${count} бронирований`;
    if (n1 === 1) return `${count} бронирование`;
    if (n1 >= 2 && n1 <= 4) return `${count} бронирования`;
    return `${count} бронирований`;
  }
  return getMessage(catalogs[locale], "plurals.bookings", { n: count });
}
