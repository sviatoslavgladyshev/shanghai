"use client";

import { CheckCircle2 } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { cn } from "@/lib/utils";

export function PhoneScanSuccess({
  referenceLabel,
  onScanNext,
  onFinish,
  className,
}: {
  referenceLabel?: string;
  onScanNext: () => void;
  onFinish: () => void;
  className?: string;
}) {
  return (
    <Card
      className={cn(
        "rounded-2xl border-border bg-card p-5 text-center shadow-sm",
        className,
      )}
      role="status"
      aria-live="polite"
    >
      <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-emerald-500/20 bg-emerald-500/10">
        <CheckCircle2 className="h-7 w-7 text-emerald-600 dark:text-emerald-400" aria-hidden />
      </div>
      <h2 className="mt-4 m-0 text-xl font-semibold tracking-tight text-foreground">
        Код отправлен
      </h2>
      <p className="mt-1.5 m-0 text-sm text-muted-foreground">
        Результат появился на компьютере.
      </p>
      <p className="mt-1 m-0 text-sm text-muted-foreground">
        Можно отсканировать следующий код.
      </p>
      {referenceLabel ? (
        <p className="mt-3 m-0 font-mono text-xs text-muted-foreground">{referenceLabel}</p>
      ) : null}
      <div className="mt-5 flex flex-col gap-2">
        <Button type="button" className="h-11 rounded-xl" onClick={onScanNext}>
          Сканировать следующий
        </Button>
        <Button type="button" variant="outline" className="h-11 rounded-xl" onClick={onFinish}>
          Завершить
        </Button>
      </div>
    </Card>
  );
}
