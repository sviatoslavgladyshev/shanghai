"use client";

import { Menu } from "lucide-react";
import { AppearanceMenu } from "@/components/appearance-menu";
import { NotificationBell } from "@/components/dashboard/notification-bell";
import { ProductTourHost } from "@/components/onboarding/product-tour";
import { VerificationBadge } from "@/components/shared/verification-badge";
import { Button } from "@/components/ui";
import { pageTitleKey } from "@/lib/nav-config";
import { useT } from "@/lib/i18n";

export function DashboardHeader({
  pathname,
  businessName,
  verificationState,
  unreadCount,
  onOpenMobileNav,
}: {
  pathname: string;
  businessName?: string;
  verificationState?: string | null;
  unreadCount: number;
  onOpenMobileNav: () => void;
}) {
  const t = useT();
  const section = pathname.split("/").filter(Boolean)[0] ?? "overview";
  const titleKey = pageTitleKey(section);
  const title = t(titleKey) === titleKey ? section : t(titleKey);

  return (
    <header className="sticky top-0 z-20 flex h-14 shrink-0 items-center justify-between gap-3 border-b border-border bg-background/90 px-4 pt-[env(safe-area-inset-top)] backdrop-blur-sm sm:px-6 lg:px-8">
      <div className="flex min-w-0 items-center gap-3">
        <Button
          type="button"
          variant="outline"
          size="icon"
          className="h-9 w-9 lg:hidden"
          aria-label={t("nav.openMenu")}
          onClick={onOpenMobileNav}
        >
          <Menu className="h-4 w-4" />
        </Button>
        <nav
          aria-label="Breadcrumb"
          className="flex min-w-0 items-center gap-1.5 text-sm"
        >
          <span className="truncate text-muted-foreground">
            {businessName || "Ateno"}
          </span>
          <VerificationBadge state={verificationState} />
          <span className="text-muted-foreground" aria-hidden>
            /
          </span>
          <span className="truncate font-semibold text-foreground">{title}</span>
        </nav>
      </div>

      <div className="flex shrink-0 items-center gap-1.5 sm:gap-2">
        <ProductTourHost />
        <AppearanceMenu />
        <NotificationBell unreadCount={unreadCount} />
      </div>
    </header>
  );
}
