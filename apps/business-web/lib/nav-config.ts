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
  Megaphone,
} from "lucide-react";
import { PAGE_TITLES } from "@/lib/page-titles";
import { hasPermission } from "@/lib/permissions";

export { PAGE_TITLES };

export type NavBadgeKind = "notifications" | "messages";

export type NavItemConfig = {
  id: string;
  href: string;
  /** i18n key under `nav.*` */
  labelKey: string;
  icon: LucideIcon;
  badge?: NavBadgeKind;
  /** Required business permission (any match). Omit = visible to all members. */
  permission?: string | string[];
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
        permission: "business.read",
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
        permission: "bookings.manage",
      },
      {
        id: "calendar",
        href: "/calendar",
        labelKey: "nav.calendar",
        icon: CalendarDays,
        permission: "bookings.manage",
      },
      {
        id: "availability",
        href: "/availability",
        labelKey: "nav.availability",
        icon: Clock3,
        permission: "bookings.manage",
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
        permission: "conversations.manage",
      },
      {
        id: "customers",
        href: "/customers",
        labelKey: "nav.customers",
        icon: Users,
        permission: "bookings.manage",
      },
      {
        id: "notifications",
        href: "/notifications",
        labelKey: "nav.notifications",
        icon: Bell,
        badge: "notifications",
        permission: "business.read",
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
        permission: "business.update",
      },
      {
        id: "catalog",
        href: "/catalog",
        labelKey: "nav.catalog",
        icon: BookOpen,
        permission: "business.update",
      },
      {
        id: "coupons",
        href: "/coupons",
        labelKey: "nav.coupons",
        icon: Tags,
        permission: "coupons.manage",
      },
      {
        id: "posts",
        href: "/posts",
        labelKey: "nav.posts",
        icon: Megaphone,
        permission: "business.update",
      },
      {
        id: "locations",
        href: "/locations",
        labelKey: "nav.locations",
        icon: MapPin,
        permission: "business.update",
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
        permission: "members.manage",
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
        permission: "business.read",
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
        // Personal settings stay available to every member.
        permission: "business.read",
      },
    ],
  },
];

const SECTION_PERMISSIONS: Record<string, string | string[] | undefined> = {
  overview: "business.read",
  bookings: "bookings.manage",
  calendar: "bookings.manage",
  availability: "bookings.manage",
  scan: "bookings.manage",
  messages: "conversations.manage",
  customers: "bookings.manage",
  notifications: "business.read",
  services: "business.update",
  catalog: "business.update",
  coupons: "coupons.manage",
  posts: "business.update",
  locations: "business.update",
  staff: "members.manage",
  analytics: "business.read",
  settings: "business.read",
};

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
  return hasPermission(permissions, item.permission);
}

export function canAccessSection(
  section: string,
  permissions: string[],
): boolean {
  return hasPermission(permissions, SECTION_PERMISSIONS[section]);
}

export function formatBadgeCount(count: number): string {
  if (count <= 0) return "";
  if (count > 99) return "99+";
  return String(count);
}

export function pageTitleKey(section: string): string {
  return `pages.${section}.title`;
}
