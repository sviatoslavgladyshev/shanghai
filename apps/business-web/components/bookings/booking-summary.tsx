"use client";

import { CalendarCheck, CalendarClock, CheckCircle2, Clock3 } from "lucide-react";
import { cn } from "@/lib/utils";

export function BookingSummary({
  today,
  pending,
  confirmed,
  completed,
  className,
}: {
  today: number;
  pending: number;
  confirmed: number;
  completed: number;
  className?: string;
}) {
  const items = [
    {
      label: "Сегодня",
      value: today,
      hint: "на выбранный день",
      icon: CalendarClock,
    },
    {
      label: "Ожидают",
      value: pending,
      hint: "подтверждения",
      icon: Clock3,
    },
    {
      label: "Подтверждены",
      value: confirmed,
      hint: "готовы принять",
      icon: CalendarCheck,
    },
    {
      label: "Завершены",
      value: completed,
      hint: "в выборке",
      icon: CheckCircle2,
    },
  ];

  return (
    <div
      className={cn(
        "grid grid-cols-2 gap-2 lg:grid-cols-4 lg:gap-3",
        className,
      )}
    >
      {items.map((item) => (
        <div
          key={item.label}
          className="flex items-center gap-3 rounded-xl border border-border bg-card px-3 py-2.5 shadow-sm"
        >
          <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
            <item.icon className="h-4 w-4 text-muted-foreground" aria-hidden />
          </span>
          <div className="min-w-0">
            <p className="m-0 text-xs text-muted-foreground">{item.label}</p>
            <p className="m-0 text-lg font-semibold tracking-tight text-foreground">
              {item.value}
            </p>
            <p className="m-0 truncate text-[11px] text-muted-foreground">{item.hint}</p>
          </div>
        </div>
      ))}
    </div>
  );
}
