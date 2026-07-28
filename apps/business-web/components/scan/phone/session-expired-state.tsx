"use client";

import { Clock3 } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { cn } from "@/lib/utils";

export function SessionExpiredState({
  onClose,
  className,
}: {
  onClose?: () => void;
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
      <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-border bg-muted">
        <Clock3 className="h-7 w-7 text-muted-foreground" aria-hidden />
      </div>
      <h2 className="mt-4 m-0 text-lg font-semibold tracking-tight text-foreground">
        Сессия завершена
      </h2>
      <p className="mt-1.5 m-0 text-sm text-muted-foreground">
        Откройте новый QR-код на компьютере.
      </p>
      {onClose ? (
        <Button
          type="button"
          variant="outline"
          className="mt-5 h-11 w-full rounded-xl"
          onClick={onClose}
        >
          Закрыть
        </Button>
      ) : null}
    </Card>
  );
}
