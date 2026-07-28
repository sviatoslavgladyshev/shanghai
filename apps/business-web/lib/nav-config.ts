import type { LucideIcon } from "lucide-react";
import {
  Bell,
  BookOpen,
  CalendarDays,
  CalendarRange,
  ChartNoAxesCombined,
  Clock3,
  LayoutDashboard,
  MapPin,
  MessageCircle,
  Settings,
  Tags,
  Users,
  Utensils,
} from "lucide-react";

export type NavBadgeKind = "notifications" | "messages";

export type NavItemConfig = {
  id: string;
  href: string;
  label: string;
  icon: LucideIcon;
  badge?: NavBadgeKind;
  permission?: string;
};

export type NavGroupConfig = {
  id: string;
  label: string;
  collapsible: boolean;
  items: NavItemConfig[];
};

export const PAGE_TITLES: Record<string, string> = {
  overview: "Обзор",
  calendar: "Календарь",
  bookings: "Бронирования",
  scan: "Сканер",
  messages: "Сообщения",
  catalog: "Каталог",
  services: "Услуги",
  staff: "Сотрудники",
  availability: "Доступность",
  coupons: "Купоны",
  customers: "Клиенты",
  notifications: "Уведомления",
  analytics: "Аналитика",
  locations: "Локации",
  settings: "Настройки",
};

export const NAV_GROUPS: NavGroupConfig[] = [
  {
    id: "overview",
    label: "Обзор",
    collapsible: false,
    items: [
      {
        id: "overview",
        href: "/overview",
        label: "Обзор",
        icon: LayoutDashboard,
      },
    ],
  },
  {
    id: "operations",
    label: "Операции",
    collapsible: true,
    items: [
      {
        id: "bookings",
        href: "/bookings",
        label: "Бронирования",
        icon: CalendarRange,
      },
      {
        id: "calendar",
        href: "/calendar",
        label: "Календарь",
        icon: CalendarDays,
      },
      {
        id: "availability",
        href: "/availability",
        label: "Доступность",
        icon: Clock3,
      },
    ],
  },
  {
    id: "customers",
    label: "Клиенты",
    collapsible: true,
    items: [
      {
        id: "messages",
        href: "/messages",
        label: "Сообщения",
        icon: MessageCircle,
        badge: "messages",
      },
      {
        id: "customers",
        href: "/customers",
        label: "Клиенты",
        icon: Users,
      },
      {
        id: "notifications",
        href: "/notifications",
        label: "Уведомления",
        icon: Bell,
        badge: "notifications",
      },
    ],
  },
  {
    id: "business",
    label: "Бизнес",
    collapsible: true,
    items: [
      {
        id: "services",
        href: "/services",
        label: "Услуги",
        icon: Utensils,
      },
      {
        id: "catalog",
        href: "/catalog",
        label: "Каталог",
        icon: BookOpen,
      },
      {
        id: "coupons",
        href: "/coupons",
        label: "Купоны",
        icon: Tags,
      },
      {
        id: "locations",
        href: "/locations",
        label: "Локации",
        icon: MapPin,
      },
    ],
  },
  {
    id: "team",
    label: "Команда",
    collapsible: true,
    items: [
      {
        id: "staff",
        href: "/staff",
        label: "Сотрудники",
        icon: Users,
      },
    ],
  },
  {
    id: "insights",
    label: "Аналитика",
    collapsible: false,
    items: [
      {
        id: "analytics",
        href: "/analytics",
        label: "Аналитика",
        icon: ChartNoAxesCombined,
      },
    ],
  },
  {
    id: "settings",
    label: "Настройки",
    collapsible: false,
    items: [
      {
        id: "settings",
        href: "/settings",
        label: "Настройки",
        icon: Settings,
      },
    ],
  },
];

export function findActiveGroupId(pathname: string): string | undefined {
  const normalized = pathname.replace(/\/$/, "") || "/";
  for (const group of NAV_GROUPS) {
    if (group.items.some((item) => normalized === item.href || normalized.startsWith(`${item.href}/`))) {
      return group.id;
    }
  }
  return undefined;
}

export function canAccessNavItem(
  item: NavItemConfig,
  permissions: string[],
): boolean {
  if (!item.permission) return true;
  if (permissions.includes("*")) return true;
  return permissions.includes(item.permission);
}

export function formatBadgeCount(count: number): string {
  if (count <= 0) return "";
  if (count > 99) return "99+";
  return String(count);
}
