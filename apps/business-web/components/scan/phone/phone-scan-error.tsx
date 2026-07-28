"use client";

import { AlertTriangle, XCircle } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { cn } from "@/lib/utils";

export function PhoneScanError({
  kind,
  title,
  description,
  onRetry,
  onRescan,
  className,
}: {
  kind: "transmission" | "unsupported" | "generic";
  title: string;
  description: string;
  onRetry?: () => void;
  onRescan?: () => void;
  className?: string;
}) {
  return (
    <Card
      className={cn(
        "rounded-2xl border-border bg-card p-5 text-center shadow-sm",
        className,
      )}
      role="alert"
    >
      <div
        className={cn(
          "mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border",
          kind === "unsupported"
            ? "border-border bg-muted"
            : "border-destructive/20 bg-destructive/10",
        )}
      >
        {kind === "unsupported" ? (
          <AlertTriangle className="h-7 w-7 text-muted-foreground" aria-hidden />
        ) : (
          <XCircle className="h-7 w-7 text-destructive" aria-hidden />
        )}
      </div>
      <h2 className="mt-4 m-0 text-lg font-semibold tracking-tight text-foreground">{title}</h2>
      <p className="mt-1.5 m-0 text-sm text-muted-foreground">{description}</p>
      <div className="mt-5 flex flex-col gap-2">
        {onRetry ? (
          <Button type="button" className="h-11 rounded-xl" onClick={onRetry}>
            Повторить
          </Button>
        ) : null}
        {onRescan ? (
          <Button type="button" variant="outline" className="h-11 rounded-xl" onClick={onRescan}>
            {kind === "unsupported" ? "Попробовать снова" : "Сканировать заново"}
          </Button>
        ) : null}
      </div>
    </Card>
  );
}
