"use client";

import Link from "next/link";
import { useEffect, useId, useRef, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { CalendarCheck, MoreHorizontal } from "lucide-react";
import { Badge, Button } from "@/components/ui";
import { apiFetch, type Booking } from "@/lib/api";
import { bookingStatusLabel, bookingStatusTone } from "@/lib/booking-labels";
import { useBusiness } from "@/lib/business-context";
import { cn } from "@/lib/utils";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

function BookingActionsMenu({
  booking,
  enabled,
  onAction,
}: {
  booking: Booking;
  enabled: boolean;
  onAction: (status: string) => void;
}) {
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const menuId = useId();
  const status = booking.status.toUpperCase();

  useEffect(() => {
    if (!open) return;
    function onPointerDown(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    }
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") setOpen(false);
    }
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [open]);

  const actions: Array<{ label: string; status?: string; href?: string }> = [
    { label: "Открыть", href: "/bookings" },
  ];
  if (enabled && status === "PENDING") {
    actions.push({ label: "Подтвердить", status: "CONFIRMED" });
    actions.push({ label: "Отменить", status: "REJECTED" });
  }
  if (enabled && status === "CONFIRMED") {
    actions.push({ label: "Отметить прибытие", status: "CHECKED_IN" });
  }

  return (
    <div ref={rootRef} className="relative">
      <Button
        type="button"
        variant="ghost"
        size="icon"
        className="h-8 w-8"
        aria-label="Действия с бронированием"
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={menuId}
        onClick={() => setOpen((value) => !value)}
      >
        <MoreHorizontal className="h-4 w-4" />
      </Button>
      {open ? (
        <div
          id={menuId}
          role="menu"
          className="absolute right-0 top-[calc(100%+4px)] z-20 min-w-[11rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md"
        >
          {actions.map((action) =>
            action.href ? (
              <Link
                key={action.label}
                href={action.href}
                role="menuitem"
                className="block rounded-lg px-2.5 py-2 text-sm text-foreground no-underline hover:bg-muted"
                onClick={() => setOpen(false)}
              >
                {action.label}
              </Link>
            ) : (
              <button
                key={action.label}
                type="button"
                role="menuitem"
                className="flex w-full rounded-lg px-2.5 py-2 text-left text-sm text-foreground hover:bg-muted"
                onClick={() => {
                  if (action.status) onAction(action.status);
                  setOpen(false);
                }}
              >
                {action.label}
              </button>
            ),
          )}
        </div>
      ) : null}
    </div>
  );
}

export function UpcomingBookings({
  items,
  enabled = true,
}: {
  items: Booking[];
  enabled?: boolean;
}) {
  const { locale } = useLocale();
  const qc = useQueryClient();
  const businessId = useBusiness().activeBusinessId;
  const action = useMutation({
    mutationFn: ({ id, status }: { id: string; status: string }) =>
      apiFetch(`/business/bookings/${id}/status`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: () =>
      qc.invalidateQueries({ queryKey: ["business", businessId, "bookings"] }),
  });

  return (
    <section className="rounded-xl border border-border bg-card shadow-sm">
      <div className="flex flex-wrap items-start justify-between gap-3 border-b border-border px-4 py-4 sm:px-5">
        <div>
          <h2 className="m-0 text-base font-semibold tracking-tight text-foreground">
            Ближайшие бронирования
          </h2>
          <p className="mt-1 text-sm text-muted-foreground">
            Следующие подтверждённые и ожидающие бронирования
          </p>
        </div>
        <Link
          href="/bookings"
          className="text-sm font-medium text-foreground underline-offset-4 hover:underline"
        >
          Все бронирования
        </Link>
      </div>

      {items.length === 0 ? (
        <div className="flex flex-col items-center px-4 py-12 text-center">
          <span className="mb-3 flex h-11 w-11 items-center justify-center rounded-xl border border-border bg-muted">
            <CalendarCheck className="h-5 w-5 text-muted-foreground" aria-hidden />
          </span>
          <p className="m-0 text-sm font-medium text-foreground">Нет ближайших бронирований</p>
          <p className="mt-1 text-sm text-muted-foreground">
            Новые бронирования появятся здесь.
          </p>
        </div>
      ) : (
        <>
          <div className="hidden md:block">
            <div className="grid grid-cols-[120px_1.2fr_1fr_110px_120px_48px] gap-3 border-b border-border px-5 py-2.5 text-xs font-medium uppercase tracking-wide text-muted-foreground">
              <span>Время</span>
              <span>Клиент</span>
              <span>Услуга</span>
              <span>Код</span>
              <span>Статус</span>
              <span />
            </div>
            {items.map((item) => (
              <div
                key={item.id}
                className="grid grid-cols-[120px_1.2fr_1fr_110px_120px_48px] items-center gap-3 border-b border-border px-5 py-3 last:border-b-0"
              >
                <span className="text-sm text-foreground">
                  {format(new Date(item.starts_at), "d MMM, HH:mm", { locale: dateFnsLocale(locale) })}
                </span>
                <span className="truncate text-sm font-medium text-foreground">
                  {item.customer_name}
                </span>
                <span className="truncate text-sm text-muted-foreground">
                  {item.party_size > 1 ? `${item.party_size} гостя` : "Услуга"}
                </span>
                <code className="truncate font-mono text-xs text-muted-foreground">
                  {item.confirmation_code}
                </code>
                <Badge className={cn("w-fit border", bookingStatusTone(item.status))}>
                  {bookingStatusLabel(item.status)}
                </Badge>
                <BookingActionsMenu
                  booking={item}
                  enabled={enabled}
                  onAction={(status) => action.mutate({ id: item.id, status })}
                />
              </div>
            ))}
          </div>

          <div className="grid gap-2 p-3 md:hidden">
            {items.map((item) => (
              <article
                key={item.id}
                className="rounded-xl border border-border bg-background p-3"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <p className="m-0 truncate text-sm font-semibold text-foreground">
                      {item.customer_name}
                    </p>
                    <p className="mt-1 text-xs text-muted-foreground">
                      {format(new Date(item.starts_at), "d MMM, HH:mm", { locale: dateFnsLocale(locale) })}
                    </p>
                  </div>
                  <BookingActionsMenu
                    booking={item}
                    enabled={enabled}
                    onAction={(status) => action.mutate({ id: item.id, status })}
                  />
                </div>
                <div className="mt-3 flex flex-wrap items-center gap-2">
                  <Badge className={cn("border", bookingStatusTone(item.status))}>
                    {bookingStatusLabel(item.status)}
                  </Badge>
                  <code className="font-mono text-xs text-muted-foreground">
                    {item.confirmation_code}
                  </code>
                </div>
              </article>
            ))}
          </div>
        </>
      )}
    </section>
  );
}
