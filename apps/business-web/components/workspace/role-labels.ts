import type { BusinessRole } from "@/lib/business-context";
import { catalogs, getMessage } from "@/lib/i18n/messages";
import type { AppLocale } from "@/lib/i18n/types";

export function roleLabel(role: string, locale: AppLocale = "en"): string {
  const key = `roles.${role}`;
  const value = getMessage(catalogs[locale], key);
  return value === key
    ? getMessage(catalogs[locale], "roles.member")
    : value;
}

export function roleAccessDescription(
  role: string,
  locale: AppLocale = "en",
): string {
  const labels: Record<BusinessRole, Record<AppLocale, string>> = {
    owner: {
      en: "Owner access",
      ru: "Доступ владельца",
      "zh-Hans": "所有者权限",
    },
    admin: {
      en: "Admin access",
      ru: "Доступ администратора",
      "zh-Hans": "管理员权限",
    },
    manager: {
      en: "Manager access",
      ru: "Доступ менеджера",
      "zh-Hans": "经理权限",
    },
    staff: {
      en: "Staff access",
      ru: "Доступ сотрудника",
      "zh-Hans": "员工权限",
    },
    viewer: {
      en: "Limited access",
      ru: "Ограниченный доступ",
      "zh-Hans": "受限权限",
    },
  };
  return (
    labels[role as BusinessRole]?.[locale] ??
    labels.viewer[locale]
  );
}

export function businessInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0] ?? ""}${parts[1][0] ?? ""}`.toUpperCase();
}
