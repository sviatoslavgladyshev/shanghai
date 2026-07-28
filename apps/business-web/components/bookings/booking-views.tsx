"use client";

import { format, isSameDay, isToday } from "date-fns";
import { Button } from "@/components/ui";
import {
  BookingActionsMenu,
  CopyBookingCode,
  bookingPrimaryAction,
} from "@/components/bookings/booking-actions";
import { BookingStatusBadge } from "@/components/bookings/booking-status-badge";
import type { Booking } from "@/lib/api";
import { cn } from "@/lib/utils";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

function initials(name: string) {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? "")
    .join("");
}

function DateCell({ value }: { value: string }) {
  const { locale } = useLocale();
  const date = new Date(value);
  return (
    <div className="min-w-0">
      <p className="m-0 text-sm font-medium text-foreground">
        {format(date, "HH:mm", { locale: dateFnsLocale(locale) })}
      </p>
      <p className="m-0 text-xs text-muted-foreground">
        {isToday(date)
          ? "Сегодня"
          : format(date, "d MMMM", { locale: dateFnsLocale(locale) })}
      </p>
    </div>
  );
}

export function BookingDetailCard({
  booking,
  enabled,
  pending,
  onStatusChange,
  onClose,
}: {
  booking: Booking;
  enabled?: boolean;
  pending?: boolean;
  onStatusChange: (status: string) => void;
  onClose: () => void;
}) {
  const { locale } = useLocale();
  const primary = bookingPrimaryAction(booking.status);

  return (
    <article
      className="rounded-2xl border border-border bg-muted/20 p-4 sm:p-5"
      aria-live="polite"
    >
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <p className="m-0 text-sm font-semibold text-foreground">Детали бронирования</p>
          <div className="mt-1">
            <CopyBookingCode code={booking.confirmation_code} />
          </div>
        </div>
        <BookingStatusBadge status={booking.status} />
      </div>
      <dl className="mt-4 m-0 grid gap-2 sm:grid-cols-2">
        <div className="rounded-xl bg-background/80 px-3.5 py-2.5">
          <dt className="text-xs text-muted-foreground">Клиент</dt>
          <dd className="m-0 mt-0.5 text-sm font-medium text-foreground">
            {booking.customer_name}
          </dd>
        </div>
        <div className="rounded-xl bg-background/80 px-3.5 py-2.5">
          <dt className="text-xs text-muted-foreground">Дата и время</dt>
          <dd className="m-0 mt-0.5 text-sm font-medium text-foreground">
            {format(new Date(booking.starts_at), "d MMMM yyyy, HH:mm", { locale: dateFnsLocale(locale) })}
          </dd>
        </div>
        <div className="rounded-xl bg-background/80 px-3.5 py-2.5">
          <dt className="text-xs text-muted-foreground">Гости</dt>
          <dd className="m-0 mt-0.5 text-sm font-medium text-foreground">
            {booking.party_size}
          </dd>
        </div>
        <div className="rounded-xl bg-background/80 px-3.5 py-2.5">
          <dt className="text-xs text-muted-foreground">Сумма</dt>
          <dd className="m-0 mt-0.5 text-sm font-medium text-foreground">
            {(booking.total_minor / 100).toLocaleString("ru-RU")} {booking.currency}
          </dd>
        </div>
      </dl>
      <div className="mt-4 flex flex-wrap gap-2">
        {enabled && primary ? (
          <Button
            type="button"
            className="h-10 w-auto rounded-xl px-4"
            disabled={pending}
            onClick={() => onStatusChange(primary.nextStatus)}
          >
            {primary.label}
          </Button>
        ) : null}
        {enabled && booking.status.toUpperCase() === "PENDING" ? (
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto rounded-xl px-4"
            disabled={pending}
            onClick={() => onStatusChange("REJECTED")}
          >
            Отклонить
          </Button>
        ) : null}
        <Button
          type="button"
          variant="outline"
          className="h-10 w-auto rounded-xl px-4"
          onClick={onClose}
        >
          Закрыть
        </Button>
      </div>
    </article>
  );
}

export function BookingTableRow({
  booking,
  selected,
  enabled,
  pending,
  onOpen,
  onStatusChange,
}: {
  booking: Booking;
  selected?: boolean;
  enabled?: boolean;
  pending?: boolean;
  onOpen: () => void;
  onStatusChange: (status: string) => void;
}) {
  const primary = bookingPrimaryAction(booking.status);

  return (
    <tr
      className={cn(
        "cursor-pointer border-b border-border transition-colors hover:bg-muted/40",
        selected && "bg-muted/40",
      )}
      onClick={onOpen}
    >
      <td className="px-4 py-3.5 align-middle sm:px-5">
        <DateCell value={booking.starts_at} />
      </td>
      <td className="px-4 py-3.5 align-middle sm:px-5">
        <div className="flex min-w-0 items-center gap-2.5">
          <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-border bg-muted text-xs font-semibold text-muted-foreground">
            {initials(booking.customer_name) || "?"}
          </span>
          <div className="min-w-0">
            <p className="m-0 truncate text-sm font-medium text-foreground">
              {booking.customer_name}
            </p>
            <p className="m-0 text-xs text-muted-foreground">
              {booking.party_size}{" "}
              {booking.party_size === 1 ? "гость" : "гостя"}
            </p>
          </div>
        </div>
      </td>
      <td className="hidden px-4 py-3.5 align-middle md:table-cell sm:px-5">
        <CopyBookingCode code={booking.confirmation_code} />
      </td>
      <td className="px-4 py-3.5 align-middle sm:px-5">
        <BookingStatusBadge status={booking.status} />
      </td>
      <td className="px-4 py-3.5 align-middle sm:px-5" onClick={(e) => e.stopPropagation()}>
        <div className="flex items-center justify-end gap-1.5">
          {enabled && primary ? (
            <Button
              type="button"
              variant="outline"
              className="hidden h-9 w-auto rounded-xl px-3 lg:inline-flex"
              disabled={pending}
              onClick={() => onStatusChange(primary.nextStatus)}
            >
              {primary.label}
            </Button>
          ) : null}
          <BookingActionsMenu
            booking={booking}
            enabled={enabled}
            onOpen={onOpen}
            onStatusChange={onStatusChange}
            onReject={
              booking.status.toUpperCase() === "PENDING"
                ? () => onStatusChange("REJECTED")
                : undefined
            }
          />
        </div>
      </td>
    </tr>
  );
}

export function BookingMobileCard({
  booking,
  selected,
  enabled,
  pending,
  onOpen,
  onStatusChange,
}: {
  booking: Booking;
  selected?: boolean;
  enabled?: boolean;
  pending?: boolean;
  onOpen: () => void;
  onStatusChange: (status: string) => void;
}) {
  const { locale } = useLocale();
  const primary = bookingPrimaryAction(booking.status);
  const date = new Date(booking.starts_at);

  return (
    <article
      className={cn(
        "cursor-pointer rounded-xl border border-border bg-card p-4 transition-colors hover:bg-muted/30",
        selected && "border-primary/30 bg-muted/30",
      )}
      onClick={onOpen}
    >
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="m-0 text-sm font-semibold text-foreground">
            {format(date, "HH:mm", { locale: dateFnsLocale(locale) })}
            <span className="ml-2 font-normal text-muted-foreground">
              {isToday(date) ? "сегодня" : format(date, "d MMM", { locale: dateFnsLocale(locale) })}
            </span>
          </p>
          <p className="mt-1 m-0 text-sm text-foreground">{booking.customer_name}</p>
          <p className="mt-0.5 m-0 text-xs text-muted-foreground">
            {booking.party_size} {booking.party_size === 1 ? "гость" : "гостя"}
          </p>
        </div>
        <div className="flex items-start gap-1" onClick={(e) => e.stopPropagation()}>
          <BookingStatusBadge status={booking.status} />
          <BookingActionsMenu
            booking={booking}
            enabled={enabled}
            onOpen={onOpen}
            onStatusChange={onStatusChange}
            onReject={
              booking.status.toUpperCase() === "PENDING"
                ? () => onStatusChange("REJECTED")
                : undefined
            }
          />
        </div>
      </div>
      <div className="mt-3 flex items-center justify-between gap-2">
        <CopyBookingCode code={booking.confirmation_code} />
        {enabled && primary ? (
          <Button
            type="button"
            className="h-9 w-auto rounded-xl px-3"
            disabled={pending}
            onClick={(event) => {
              event.stopPropagation();
              onStatusChange(primary.nextStatus);
            }}
          >
            {primary.label}
          </Button>
        ) : null}
      </div>
    </article>
  );
}

export function BookingDayAgenda({
  day,
  items,
  selectedId,
  enabled,
  pending,
  onOpen,
  onStatusChange,
}: {
  day: Date;
  items: Booking[];
  selectedId?: string;
  enabled?: boolean;
  pending?: boolean;
  onOpen: (booking: Booking) => void;
  onStatusChange: (booking: Booking, status: string) => void;
}) {
  const dayItems = items
    .filter((item) => isSameDay(new Date(item.starts_at), day))
    .sort(
      (a, b) => new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime(),
    );

  if (!dayItems.length) {
    return (
      <div className="rounded-xl border border-dashed border-border px-4 py-10 text-center text-sm text-muted-foreground">
        На этот день бронирований нет
      </div>
    );
  }

  return (
    <div className="space-y-2">
      {dayItems.map((booking) => (
        <BookingMobileCard
          key={booking.id}
          booking={booking}
          selected={selectedId === booking.id}
          enabled={enabled}
          pending={pending}
          onOpen={() => onOpen(booking)}
          onStatusChange={(status) => onStatusChange(booking, status)}
        />
      ))}
    </div>
  );
}

export function BookingWeekGrid({
  days,
  items,
  selectedId,
  onOpen,
  onSelectDay,
}: {
  days: Date[];
  items: Booking[];
  selectedId?: string;
  onOpen: (booking: Booking) => void;
  onSelectDay: (day: Date) => void;
}) {
  const { locale } = useLocale();
  return (
    <div className="grid gap-2 md:grid-cols-7">
      {days.map((day) => {
        const dayItems = items
          .filter((item) => isSameDay(new Date(item.starts_at), day))
          .sort(
            (a, b) =>
              new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime(),
          );
        return (
          <div
            key={day.toISOString()}
            className={cn(
              "min-h-[140px] rounded-xl border border-border bg-muted/10 p-2",
              isToday(day) && "border-primary/40 bg-primary/5",
            )}
          >
            <button
              type="button"
              className="mb-2 flex w-full items-center justify-between rounded-lg px-1 py-0.5 text-left hover:bg-muted/50"
              onClick={() => onSelectDay(day)}
            >
              <span className="text-xs font-medium text-muted-foreground">
                {format(day, "EEEEEE", { locale: dateFnsLocale(locale) })}
              </span>
              <span
                className={cn(
                  "text-sm font-semibold text-foreground",
                  isToday(day) && "text-primary",
                )}
              >
                {format(day, "d")}
              </span>
            </button>
            <div className="space-y-1.5">
              {dayItems.slice(0, 4).map((booking) => (
                <button
                  key={booking.id}
                  type="button"
                  className={cn(
                    "w-full rounded-lg border border-border bg-card px-2 py-1.5 text-left transition-colors hover:bg-muted",
                    selectedId === booking.id && "border-primary/40 bg-muted",
                  )}
                  onClick={() => onOpen(booking)}
                >
                  <p className="m-0 text-[11px] font-medium text-foreground">
                    {format(new Date(booking.starts_at), "HH:mm")}
                  </p>
                  <p className="m-0 truncate text-[11px] text-muted-foreground">
                    {booking.customer_name}
                  </p>
                </button>
              ))}
              {dayItems.length > 4 ? (
                <p className="m-0 px-1 text-[11px] text-muted-foreground">
                  +{dayItems.length - 4} ещё
                </p>
              ) : null}
            </div>
          </div>
        );
      })}
    </div>
  );
}
