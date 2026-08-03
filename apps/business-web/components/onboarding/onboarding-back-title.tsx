"use client";

import { ArrowLeft } from "lucide-react";
import { Button } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export function OnboardingBackTitle({
  title,
  hint,
  onBack,
  className,
}: {
  title: string;
  hint?: string;
  onBack?: () => void;
  className?: string;
}) {
  const t = useT();
  return (
    <div className={cn("grid gap-2", className)}>
      <div className="flex items-start gap-2">
        {onBack ? (
          <Button
            type="button"
            variant="ghost"
            size="icon"
            className="-ml-2 mt-0.5 h-9 w-9 shrink-0 rounded-full"
            onClick={onBack}
            aria-label={t("common.back")}
          >
            <ArrowLeft className="h-4 w-4" aria-hidden />
          </Button>
        ) : null}
        <h1 className="m-0 min-w-0 flex-1 text-2xl font-semibold tracking-tight text-foreground">
          {title}
        </h1>
      </div>
      {hint ? (
        <p
          className={cn(
            "m-0 text-sm text-muted-foreground",
            onBack ? "pl-11" : undefined,
          )}
        >
          {hint}
        </p>
      ) : null}
    </div>
  );
}
