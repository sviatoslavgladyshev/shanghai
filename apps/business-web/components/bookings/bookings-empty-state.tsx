"use client";

import { CalendarX2 } from "lucide-react";
import { Button } from "@/components/ui";

export function BookingsEmptyState({
  filtered,
  onReset,
}: {
  filtered?: boolean;
  onReset?: () => void;
}) {
  return (
    <div className="flex flex-col items-center justify-center px-4 py-14 text-center">
      <span className="mb-3 flex h-12 w-12 items-center justify-center rounded-2xl border border-border bg-muted">
        <CalendarX2 className="h-5 w-5 text-muted-foreground" aria-hidden />
      </span>
      <p className="m-0 text-sm font-semibold text-foreground">Бронирований не найдено</p>
      <p className="mt-1.5 max-w-sm text-sm text-muted-foreground">
        {filtered
          ? "Измените фильтры или выберите другую дату."
          : "Как только появятся бронирования, они отобразятся здесь."}
      </p>
      {filtered && onReset ? (
        <Button
          type="button"
          variant="outline"
          className="mt-4 h-10 w-auto rounded-xl px-4"
          onClick={onReset}
        >
          Сбросить фильтры
        </Button>
      ) : null}
    </div>
  );
}
