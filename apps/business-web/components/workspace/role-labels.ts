import type { BusinessRole } from "@/lib/business-context";

const ROLE_LABELS: Record<BusinessRole, string> = {
  owner: "Владелец",
  admin: "Администратор",
  manager: "Менеджер",
  staff: "Сотрудник",
  viewer: "Участник",
};

const ROLE_ACCESS: Record<BusinessRole, string> = {
  owner: "Доступ владельца",
  admin: "Доступ администратора",
  manager: "Доступ менеджера",
  staff: "Доступ сотрудника",
  viewer: "Ограниченный доступ",
};

export function roleLabel(role: string): string {
  return ROLE_LABELS[role as BusinessRole] ?? "Участник";
}

export function roleAccessDescription(role: string): string {
  return ROLE_ACCESS[role as BusinessRole] ?? "Доступ участника";
}

export function businessInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0] ?? ""}${parts[1][0] ?? ""}`.toUpperCase();
}
