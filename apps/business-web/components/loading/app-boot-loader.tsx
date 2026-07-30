"use client";

import { useEffect, useState } from "react";
import { AlertTriangle, Sparkles } from "lucide-react";
import { Button } from "@/components/ui";
import { useDelayedLoading } from "@/hooks/use-delayed-loading";
import { cn } from "@/lib/utils";

type AppBootLoaderProps = {
  active?: boolean;
  label?: string;
  longLabel?: string;
  error?: string | null;
  onRetry?: () => void;
  retryLabel?: string;
  onSignOut?: () => void;
  className?: string;
};

export function AppBootLoader({
  active = true,
  label = "Подготавливаем рабочее пространство…",
  longLabel = "Загрузка занимает больше времени, чем обычно.",
  error,
  onRetry,
  retryLabel = "Повторить",
  onSignOut,
  className,
}: AppBootLoaderProps) {
  const showLoader = useDelayedLoading(active && !error, 200, 280);
  const [showLabel, setShowLabel] = useState(false);
  const [showLong, setShowLong] = useState(false);

  useEffect(() => {
    if (!showLoader || error) {
      setShowLabel(false);
      setShowLong(false);
      return;
    }
    const labelTimer = window.setTimeout(() => setShowLabel(true), 700);
    const longTimer = window.setTimeout(() => setShowLong(true), 9000);
    return () => {
      window.clearTimeout(labelTimer);
      window.clearTimeout(longTimer);
    };
  }, [showLoader, error]);

  if (error) {
    return (
      <main
        className={cn(
          "grid min-h-svh place-items-center bg-background px-6 text-foreground",
          className,
        )}
      >
        <div className="w-full max-w-sm rounded-2xl border border-border bg-card p-6 text-center shadow-sm">
          <AlertTriangle className="mx-auto h-6 w-6 text-destructive" aria-hidden />
          <h1 className="mt-3 text-base font-semibold tracking-tight">
            Не удалось загрузить приложение
          </h1>
          <p className="mt-2 text-sm text-muted-foreground">
            {error || "Проверьте соединение и повторите попытку."}
          </p>
          <div className="mt-5 flex flex-col gap-2">
            {onRetry ? (
              <Button type="button" onClick={onRetry}>
                {retryLabel}
              </Button>
            ) : null}
            {onSignOut ? (
              <Button type="button" variant="outline" onClick={onSignOut}>
                Выйти
              </Button>
            ) : null}
          </div>
        </div>
      </main>
    );
  }

  if (!active) return null;
  if (!showLoader) {
    return (
      <main
        className={cn("min-h-svh bg-background", className)}
        aria-hidden
      />
    );
  }

  return (
    <main
      role="status"
      aria-live="polite"
      className={cn(
        "grid min-h-svh place-items-center bg-background px-6 text-foreground",
        className,
      )}
    >
      <div className="flex w-[min(100%,260px)] flex-col items-center text-center">
        <div className="flex items-center gap-2.5">
          <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-card shadow-sm">
            <Sparkles className="h-4 w-4" aria-hidden />
          </span>
          <span className="text-[15px] font-semibold tracking-tight">Ateno Business</span>
        </div>

        <div
          className="mt-6 h-1 w-[150px] overflow-hidden rounded-full bg-muted"
          aria-hidden
        >
          <div className="boot-progress h-full w-1/2 rounded-full bg-foreground/70" />
        </div>

        <p className="sr-only">{label}</p>
        {showLabel ? (
          <p className="mt-4 text-sm text-muted-foreground">{label}</p>
        ) : null}
        {showLong ? (
          <div className="mt-4 space-y-3">
            <p className="text-xs text-muted-foreground">{longLabel}</p>
            {onRetry ? (
              <Button type="button" variant="outline" size="sm" className="w-auto px-3" onClick={onRetry}>
                {retryLabel}
              </Button>
            ) : null}
          </div>
        ) : null}
      </div>
    </main>
  );
}
