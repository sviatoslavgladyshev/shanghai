"use client";

import { X } from "lucide-react";
import { Button } from "@/components/ui";
import { cn } from "@/lib/utils";

export function PhoneScannerHeader({
  onClose,
  className,
}: {
  onClose?: () => void;
  className?: string;
}) {
  return (
    <header className={cn("shrink-0 space-y-3", className)}>
      <div className="flex items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <span
            className="flex h-8 w-8 items-center justify-center rounded-xl bg-primary text-xs font-bold text-primary-foreground"
            aria-hidden
          >
            A
          </span>
          <span className="text-sm font-semibold tracking-tight text-foreground">
            Ateno Scanner
          </span>
        </div>
        {onClose ? (
          <Button
            type="button"
            variant="ghost"
            size="icon"
            className="h-11 w-11 rounded-full"
            aria-label="Завершить сессию"
            onClick={onClose}
          >
            <X className="h-5 w-5" aria-hidden />
          </Button>
        ) : null}
      </div>
      <div className="space-y-1">
        <h1 className="m-0 text-xl font-semibold tracking-tight text-foreground sm:text-2xl">
          Сканирование кода
        </h1>
        <p className="m-0 text-sm text-muted-foreground">
          Наведите камеру на QR-код гостя или купона.
        </p>
      </div>
    </header>
  );
}
