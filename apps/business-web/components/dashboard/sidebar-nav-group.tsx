"use client";

import Link from "next/link";
import { ChevronRight } from "lucide-react";
import {
  Collapsible,
  CollapsibleContent,
  CollapsibleTrigger,
  Tooltip,
} from "@/components/ui/collapsible";
import {
  formatBadgeCount,
  type NavGroupConfig,
  type NavItemConfig,
} from "@/lib/nav-config";
import { cn } from "@/lib/utils";

type LabeledNavItem = NavItemConfig & { label: string };
type LabeledNavGroup = Omit<NavGroupConfig, "items"> & {
  label: string;
  items: LabeledNavItem[];
};

function NavLink({
  item,
  active,
  collapsed,
  badgeCount,
}: {
  item: LabeledNavItem;
  active: boolean;
  collapsed: boolean;
  badgeCount?: number;
}) {
  const Icon = item.icon;
  const badge = formatBadgeCount(badgeCount ?? 0);
  const content = (
    <Link
      href={item.href}
      aria-current={active ? "page" : undefined}
      aria-label={collapsed ? item.label : undefined}
      title={collapsed ? item.label : undefined}
      data-tour={item.id}
      className={cn(
        "relative flex items-center gap-2.5 rounded-lg text-sm font-medium transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        collapsed ? "h-10 w-10 justify-center" : "min-h-9 px-2.5 py-2",
        active
          ? "bg-muted text-foreground"
          : "text-muted-foreground hover:bg-muted/70 hover:text-foreground",
      )}
    >
      <Icon className="h-4 w-4 shrink-0" aria-hidden />
      {!collapsed ? <span className="flex-1 truncate">{item.label}</span> : null}
      {!collapsed && badge ? (
        <span className="rounded-full bg-primary px-1.5 py-0.5 text-[10px] font-semibold leading-none text-primary-foreground">
          {badge}
        </span>
      ) : null}
      {collapsed && badge ? (
        <span className="absolute right-1 top-1 h-2 w-2 rounded-full bg-primary" aria-hidden />
      ) : null}
      {badge ? <span className="sr-only">{badge}</span> : null}
    </Link>
  );

  if (collapsed) {
    return (
      <Tooltip label={item.label} className="flex w-full justify-center">
        {content}
      </Tooltip>
    );
  }
  return content;
}

export function SidebarNavGroup({
  group,
  pathname,
  collapsed,
  open,
  onOpenChange,
  badges,
}: {
  group: LabeledNavGroup;
  pathname: string;
  collapsed: boolean;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  badges: { notifications: number; messages: number };
}) {
  const normalized = pathname.replace(/\/$/, "") || "/";
  const effective = normalized === "/" ? "/overview" : normalized;

  function badgeFor(item: NavItemConfig) {
    if (item.badge === "notifications") return badges.notifications;
    if (item.badge === "messages") return badges.messages;
    return 0;
  }

  if (!group.collapsible || collapsed) {
    return (
      <div className={cn("space-y-0.5", collapsed && "flex flex-col items-center")}>
        {!collapsed && group.collapsible ? (
          <p className="px-2.5 pb-1 pt-3 text-[11px] font-semibold uppercase tracking-[0.08em] text-muted-foreground">
            {group.label}
          </p>
        ) : null}
        {group.items.map((item) => (
          <NavLink
            key={item.id}
            item={item}
            collapsed={collapsed}
            active={effective === item.href || effective.startsWith(`${item.href}/`)}
            badgeCount={badgeFor(item)}
          />
        ))}
      </div>
    );
  }

  return (
    <Collapsible open={open}>
      <CollapsibleTrigger
        aria-expanded={open}
        onClick={() => onOpenChange(!open)}
        className="justify-between"
      >
        <span>{group.label}</span>
        <ChevronRight
          className={cn(
            "h-4 w-4 transition-transform duration-150",
            open && "rotate-90",
          )}
          aria-hidden
        />
      </CollapsibleTrigger>
      <CollapsibleContent open={open} className="ml-2 border-l border-border pl-2">
        {group.items.map((item) => (
          <NavLink
            key={item.id}
            item={item}
            collapsed={false}
            active={effective === item.href || effective.startsWith(`${item.href}/`)}
            badgeCount={badgeFor(item)}
          />
        ))}
      </CollapsibleContent>
    </Collapsible>
  );
}
