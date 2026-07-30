"use client";

import { BadgeCheck, Clock3, ShieldX } from "lucide-react";
import { Badge } from "@/components/ui";
import { Tooltip } from "@/components/ui/collapsible";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export type VerificationState =
  | "PENDING"
  | "APPROVED"
  | "REJECTED"
  | string
  | null
  | undefined;

function normalizeState(
  state: VerificationState,
): "PENDING" | "APPROVED" | "REJECTED" {
  if (state === "APPROVED" || state === "verified") return "APPROVED";
  if (state === "REJECTED" || state === "rejected") return "REJECTED";
  return "PENDING";
}

export function verificationToneClass(state: VerificationState) {
  const normalized = normalizeState(state);
  if (normalized === "APPROVED") {
    return "border-emerald-500/30 text-emerald-700 dark:text-emerald-300 bg-emerald-500/5";
  }
  if (normalized === "REJECTED") {
    return "border-destructive/30 text-destructive bg-destructive/5";
  }
  return "border-amber-500/30 text-amber-700 dark:text-amber-300 bg-amber-500/5";
}

export function VerificationBadge({
  state,
  withPrefix = false,
  variant = "icon",
  className,
}: {
  state?: VerificationState;
  withPrefix?: boolean;
  /** Compact icon for chrome; text for settings / overview. */
  variant?: "icon" | "text";
  className?: string;
}) {
  const t = useT();
  const normalized = normalizeState(state);
  const label =
    normalized === "APPROVED"
      ? t("verification.approved")
      : normalized === "REJECTED"
        ? t("verification.rejected")
        : t("verification.pending");
  const fullLabel = withPrefix ? t("verification.badge", { label }) : label;

  const Icon =
    normalized === "APPROVED"
      ? BadgeCheck
      : normalized === "REJECTED"
        ? ShieldX
        : Clock3;

  if (variant === "icon") {
    return (
      <Tooltip label={fullLabel} side="top">
        <span
          role="img"
          aria-label={fullLabel}
          title={fullLabel}
          className={cn(
            "inline-flex h-6 w-6 shrink-0 items-center justify-center rounded-full border",
            verificationToneClass(normalized),
            className,
          )}
        >
          <Icon className="h-3.5 w-3.5" aria-hidden />
        </span>
      </Tooltip>
    );
  }

  return (
    <Badge
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-xs font-medium",
        verificationToneClass(normalized),
        className,
      )}
    >
      <Icon className="h-3.5 w-3.5" aria-hidden />
      {fullLabel}
    </Badge>
  );
}
