"use client";

import Link from "next/link";
import { Bell, Menu } from "lucide-react";
import { ThemeMenu } from "@/components/auth/theme-menu";
import { Button } from "@/components/ui";
import { PAGE_TITLES, formatBadgeCount } from "@/lib/nav-config";
import { cn } from "@/lib/utils";

export function DashboardHeader({
  pathname,
  businessName,
  unreadCount,
  onOpenMobileNav,
}: {
  pathname: string;
  businessName?: string;
  unreadCount: number;
  onOpenMobileNav: () => void;
}) {
  const section = pathname.split("/").filter(Boolean)[0] ?? "overview";
  const title = PAGE_TITLES[section] ?? section;
  const badge = formatBadgeCount(unreadCount);

  return (
    <header className="sticky top-0 z-20 flex h-14 shrink-0 items-center justify-between gap-3 border-b border-border bg-background/90 px-4 backdrop-blur-sm sm:px-6 lg:px-8">
      <div className="flex min-w-0 items-center gap-3">
        <Button
          type="button"
          variant="outline"
          size="icon"
          className="h-9 w-9 lg:hidden"
          aria-label="Открыть меню"
          onClick={onOpenMobileNav}
        >
          <Menu className="h-4 w-4" />
        </Button>
        <nav
          aria-label="Хлебные крошки"
          className="flex min-w-0 items-center gap-1.5 text-sm"
        >
          <span className="truncate text-muted-foreground">
            {businessName || "Ateno"}
          </span>
          <span className="text-muted-foreground" aria-hidden>
            /
          </span>
          <span className="truncate font-semibold text-foreground">{title}</span>
        </nav>
      </div>

      <div className="flex shrink-0 items-center gap-2">
        <ThemeMenu />
        <Link
          href="/notifications"
          aria-label={badge ? `Уведомления, ${badge}` : "Уведомления"}
          className={cn(
            "relative inline-flex h-9 w-9 items-center justify-center rounded-lg border border-border bg-card text-foreground transition-colors duration-150 hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
          )}
        >
          <Bell className="h-4 w-4" aria-hidden />
          {badge ? (
            <span className="absolute -right-1 -top-1 min-w-4 rounded-full bg-primary px-1 py-0.5 text-center text-[10px] font-semibold leading-none text-primary-foreground">
              {badge}
            </span>
          ) : null}
        </Link>
      </div>
    </header>
  );
}
