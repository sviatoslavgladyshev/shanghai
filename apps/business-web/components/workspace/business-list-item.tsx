"use client";

import { ChevronRight, Loader2 } from "lucide-react";
import {
  Avatar,
  AvatarFallback,
  Badge,
} from "@/components/ui";
import { VerificationBadge } from "@/components/shared/verification-badge";
import type { Membership } from "@/lib/business-context";
import { useLocale } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import {
  businessInitials,
  roleAccessDescription,
  roleLabel,
} from "./role-labels";

export function BusinessListItem({
  business,
  isLastUsed,
  selecting,
  disabled,
  onSelect,
}: {
  business: Membership;
  isLastUsed?: boolean;
  selecting?: boolean;
  disabled?: boolean;
  onSelect: () => void;
}) {
  const { locale, t } = useLocale();
  const label = roleLabel(business.role, locale);
  const meta = roleAccessDescription(business.role, locale);

  return (
    <button
      type="button"
      disabled={disabled}
      aria-busy={selecting || undefined}
      aria-label={`${business.businessName}, ${label}`}
      onClick={onSelect}
      className={cn(
        "group flex w-full min-h-[76px] items-center gap-3 rounded-xl border border-border bg-card px-3.5 py-3 text-left transition-colors duration-150",
        "hover:border-foreground/20 hover:bg-muted/60",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        "active:scale-[0.995] disabled:pointer-events-none disabled:opacity-60",
        selecting && "border-foreground/20 bg-muted/60",
      )}
    >
      <Avatar className="h-12 w-12">
        <AvatarFallback>{businessInitials(business.businessName)}</AvatarFallback>
      </Avatar>

      <span className="min-w-0 flex-1">
        <span className="flex flex-wrap items-center gap-2">
          <span className="truncate text-sm font-semibold tracking-tight text-foreground sm:text-[15px]">
            {business.businessName}
          </span>
          <VerificationBadge state={business.verificationState} />
          {isLastUsed ? <Badge className="shrink-0">{t("workspace.lastUsed")}</Badge> : null}
        </span>
        <span className="mt-1 block truncate text-sm text-muted-foreground">
          {meta}
        </span>
      </span>

      <Badge className="shrink-0">{label}</Badge>

      <span className="flex h-8 w-8 shrink-0 items-center justify-center text-muted-foreground">
        {selecting ? (
          <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
        ) : (
          <ChevronRight
            className="h-4 w-4 transition-transform duration-150 group-hover:translate-x-0.5"
            aria-hidden
          />
        )}
      </span>
    </button>
  );
}
