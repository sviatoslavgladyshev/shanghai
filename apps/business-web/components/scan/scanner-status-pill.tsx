"use client";

import { Loader2, ScanLine } from "lucide-react";
import { cn } from "@/lib/utils";

export function ScannerStatusPill({
  label,
  busy,
  className,
}: {
  label: string;
  busy?: boolean;
  className?: string;
}) {
  return (
    <div
      className={cn(
        "absolute left-3 top-3 z-20 inline-flex h-8 items-center gap-1.5 rounded-full border border-border bg-background/85 px-3 text-xs font-medium text-foreground shadow-sm backdrop-blur-md sm:left-4 sm:top-4",
        className,
      )}
      aria-live="polite"
    >
      {busy ? (
        <Loader2 className="h-3.5 w-3.5 animate-spin text-muted-foreground" aria-hidden />
      ) : (
        <ScanLine className="h-3.5 w-3.5 text-muted-foreground" aria-hidden />
      )}
      {label}
    </div>
  );
}
