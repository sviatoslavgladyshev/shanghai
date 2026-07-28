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
import { PAGE_TITLES } from "@/lib/page-titles";

export { PAGE_TITLES };

export type NavBadgeKind = "notifications" | "messages";

export type NavItemConfig = {
  id: string;
  href: string;
  /** i18n key under `nav.*` */
  labelKey: string;
  icon: LucideIcon;
  badge?: NavBadgeKind;
  permission?: string;
};

export type NavGroupConfig = {
  id: string;
  /** i18n key under `nav.*` */
  labelKey: string;
  collapsible: boolean;
  items: NavItemConfig[];
};

export const NAV_GROUPS: NavGroupConfig[] = [
  {
    id: "overview",
    labelKey: "nav.overview",
    collapsible: false,
    items: [
      {
        id: "overview",
        href: "/overview",
        labelKey: "nav.overview",
        icon: LayoutDashboard,
      },
    ],
  },
  {
    id: "operations",
    labelKey: "nav.operations",
    collapsible: true,
    items: [
      {
        id: "bookings",
        href: "/bookings",
        labelKey: "nav.bookings",
        icon: CalendarRange,
      },
      {
        id: "calendar",
        href: "/calendar",
        labelKey: "nav.calendar",
        icon: CalendarDays,
      },
      {
        id: "availability",
        href: "/availability",
        labelKey: "nav.availability",
        icon: Clock3,
      },
    ],
  },
  {
    id: "customers",
    labelKey: "nav.customersGroup",
    collapsible: true,
    items: [
      {
        id: "messages",
        href: "/messages",
        labelKey: "nav.messages",
        icon: MessageCircle,
        badge: "messages",
      },
      {
        id: "customers",
        href: "/customers",
        labelKey: "nav.customers",
        icon: Users,
      },
      {
        id: "notifications",
        href: "/notifications",
        labelKey: "nav.notifications",
        icon: Bell,
        badge: "notifications",
      },
    ],
  },
  {
    id: "business",
    labelKey: "nav.business",
    collapsible: true,
    items: [
      {
        id: "services",
        href: "/services",
        labelKey: "nav.services",
        icon: Utensils,
      },
      {
        id: "catalog",
        href: "/catalog",
        labelKey: "nav.catalog",
        icon: BookOpen,
      },
      {
        id: "coupons",
        href: "/coupons",
        labelKey: "nav.coupons",
        icon: Tags,
      },
      {
        id: "locations",
        href: "/locations",
        labelKey: "nav.locations",
        icon: MapPin,
      },
    ],
  },
  {
    id: "team",
    labelKey: "nav.team",
    collapsible: true,
    items: [
      {
        id: "staff",
        href: "/staff",
        labelKey: "nav.staff",
        icon: Users,
      },
    ],
  },
  {
    id: "insights",
    labelKey: "nav.insights",
    collapsible: false,
    items: [
      {
        id: "analytics",
        href: "/analytics",
        labelKey: "nav.analytics",
        icon: ChartNoAxesCombined,
      },
    ],
  },
  {
    id: "settings",
    labelKey: "nav.settings",
    collapsible: false,
    items: [
      {
        id: "settings",
        href: "/settings",
        labelKey: "nav.settings",
        icon: Settings,
      },
    ],
  },
];

export function findActiveGroupId(pathname: string): string | undefined {
  const normalized = pathname.replace(/\/$/, "") || "/";
  const effective = normalized === "/" ? "/overview" : normalized;
  for (const group of NAV_GROUPS) {
    if (
      group.items.some(
        (item) =>
          effective === item.href || effective.startsWith(`${item.href}/`),
      )
    ) {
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

export function pageTitleKey(section: string): string {
  return `pages.${section}.title`;
}
