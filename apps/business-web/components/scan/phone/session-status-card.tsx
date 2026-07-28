"use client";

import { AlertTriangle, RefreshCw, WifiOff } from "lucide-react";
import { Button } from "@/components/ui";
import { cn } from "@/lib/utils";

export type SessionConnectionState = "connected" | "disconnected" | "expired";

export function SessionStatusCard({
  state,
  businessName,
  expiresLabel,
  onReconnect,
  onClose,
  className,
}: {
  state: SessionConnectionState;
  businessName?: string;
  expiresLabel?: string;
  onReconnect?: () => void;
  onClose?: () => void;
  className?: string;
}) {
  if (state === "expired") {
    return (
      <div
        className={cn(
          "rounded-xl border border-destructive/20 bg-destructive/5 px-3 py-2.5",
          className,
        )}
        role="alert"
      >
        <div className="flex items-start gap-2.5">
          <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-destructive" aria-hidden />
          <div className="min-w-0 flex-1 space-y-2">
            <div>
              <p className="m-0 text-sm font-medium text-foreground">Сессия завершена</p>
              <p className="mt-0.5 text-xs text-muted-foreground">
                Откройте новый QR-код на компьютере.
              </p>
            </div>
            {onClose ? (
              <Button
                type="button"
                variant="outline"
                className="h-10 w-full rounded-xl"
                onClick={onClose}
              >
                Закрыть
              </Button>
            ) : null}
          </div>
        </div>
      </div>
    );
  }

  if (state === "disconnected") {
    return (
      <div
        className={cn(
          "rounded-xl border border-amber-500/20 bg-amber-500/5 px-3 py-2.5",
          className,
        )}
        role="alert"
      >
        <div className="flex items-start gap-2.5">
          <WifiOff className="mt-0.5 h-4 w-4 shrink-0 text-amber-700 dark:text-amber-300" aria-hidden />
          <div className="min-w-0 flex-1 space-y-2">
            <div>
              <p className="m-0 text-sm font-medium text-foreground">Соединение потеряно</p>
              <p className="mt-0.5 text-xs text-muted-foreground">
                Проверьте сеть и подключитесь снова.
              </p>
            </div>
            {onReconnect ? (
              <Button
                type="button"
                variant="outline"
                className="h-10 w-full rounded-xl"
                onClick={onReconnect}
              >
                <RefreshCw className="h-4 w-4" aria-hidden />
                Подключиться снова
              </Button>
            ) : null}
          </div>
        </div>
      </div>
    );
  }

  return (
    <div
      className={cn(
        "rounded-xl border border-border bg-muted/30 px-3 py-2.5",
        className,
      )}
      aria-live="polite"
    >
      <div className="flex items-start gap-2.5">
        <span
          className="mt-1.5 h-2 w-2 shrink-0 rounded-full bg-emerald-500 shadow-[0_0_0_3px_rgba(16,185,129,0.18)]"
          aria-hidden
        />
        <div className="min-w-0 space-y-0.5">
          <p className="m-0 text-sm font-medium text-foreground">
            Подключено к Ateno Business
          </p>
          <p className="m-0 text-xs text-muted-foreground">
            {[businessName, "Сессия активна", expiresLabel].filter(Boolean).join(" · ")}
          </p>
          <p className="m-0 text-xs text-muted-foreground">
            Результат автоматически появится на компьютере.
          </p>
        </div>
      </div>
    </div>
  );
}
