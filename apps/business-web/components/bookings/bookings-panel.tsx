"use client";

import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  addDays,
  addWeeks,
  endOfDay,
  endOfWeek,
  format,
  isSameDay,
  startOfDay,
  startOfWeek,
  subDays,
  subWeeks,
} from "date-fns";
import {
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  List,
  Loader2,
  Search,
} from "lucide-react";
import { useRouter, useSearchParams } from "next/navigation";
import { BookingSummary } from "@/components/bookings/booking-summary";
import { BookingsEmptyState } from "@/components/bookings/bookings-empty-state";
import {
  BookingDayAgenda,
  BookingDetailCard,
  BookingMobileCard,
  BookingTableRow,
  BookingWeekGrid,
} from "@/components/bookings/booking-views";
import { Alert, Button, Card, Input, Separator } from "@/components/ui";
import { apiFetch, type Booking } from "@/lib/api";
import { BOOKING_STATUS_FILTERS } from "@/lib/booking-labels";
import { useBusiness } from "@/lib/business-context";
import { cn } from "@/lib/utils";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

export type BookingsViewMode = "list" | "day" | "week";

function matchesSearch(booking: Booking, query: string) {
  if (!query.trim()) return true;
  const needle = query.trim().toLowerCase();
  return (
    booking.customer_name.toLowerCase().includes(needle) ||
    booking.confirmation_code.toLowerCase().includes(needle) ||
    booking.id.toLowerCase().includes(needle)
  );
}

function inDayRange(booking: Booking, day: Date) {
  return isSameDay(new Date(booking.starts_at), day);
}

function inWeekRange(booking: Booking, weekStart: Date) {
  const start = startOfWeek(weekStart, { weekStartsOn: 1 });
  const end = endOfWeek(weekStart, { weekStartsOn: 1 });
  const value = new Date(booking.starts_at).getTime();
  return value >= start.getTime() && value <= end.getTime();
}

export function BookingsPanel({
  enabled,
  initialView = "list",
}: {
  enabled: boolean;
  initialView?: BookingsViewMode;
}) {
  const { locale } = useLocale();
  const businessId = useBusiness().activeBusinessId;
  const router = useRouter();
  const searchParams = useSearchParams();
  const qc = useQueryClient();

  const [view, setView] = useState<BookingsViewMode>(initialView);
  const [status, setStatus] = useState("");
  const [search, setSearch] = useState("");
  const [cursor, setCursor] = useState(() => startOfDay(new Date()));
  const [selectedId, setSelectedId] = useState<string | undefined>();

  const focusBookingId = searchParams.get("bookingId") ?? undefined;
  const focusCode = searchParams.get("code") ?? undefined;

  useEffect(() => {
    setView(initialView);
  }, [initialView]);

  const query = useQuery({
    queryKey: ["business", businessId, "bookings"],
    queryFn: () =>
      apiFetch<Booking[]>(`/business/bookings?businessId=${businessId}`),
    enabled: enabled && !!businessId,
  });

  const action = useMutation({
    mutationFn: ({ id, status: next }: { id: string; status: string }) =>
      apiFetch(`/business/bookings/${id}/status`, {
        method: "PATCH",
        body: JSON.stringify({ status: next }),
      }),
    onSuccess: () =>
      qc.invalidateQueries({ queryKey: ["business", businessId, "bookings"] }),
  });

  const items = query.data ?? [];

  const focused =
    items.find((x) => focusBookingId && x.id === focusBookingId) ||
    items.find(
      (x) =>
        focusCode &&
        x.confirmation_code.toUpperCase() === focusCode.toUpperCase(),
    ) ||
    null;

  useEffect(() => {
    if (focused?.id) setSelectedId(focused.id);
  }, [focused?.id]);

  const filtered = useMemo(() => {
    return items
      .filter((booking) => {
        if (status) {
          const current = booking.status.toUpperCase();
          if (status === "CANCELLED") {
            if (
              !["CANCELLED", "CANCELLED_BY_CUSTOMER", "REJECTED"].includes(
                current,
              )
            ) {
              return false;
            }
          } else if (current !== status) {
            return false;
          }
        }
        if (!matchesSearch(booking, search)) return false;
        if (view === "day") return inDayRange(booking, cursor);
        if (view === "week") return inWeekRange(booking, cursor);
        return true;
      })
      .slice()
      .sort(
        (a, b) =>
          new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime(),
      );
  }, [items, status, search, view, cursor]);

  const summary = useMemo(() => {
    const today = items.filter((booking) =>
      isSameDay(new Date(booking.starts_at), new Date()),
    ).length;
    const pending = items.filter(
      (booking) => booking.status.toUpperCase() === "PENDING",
    ).length;
    const confirmed = items.filter(
      (booking) => booking.status.toUpperCase() === "CONFIRMED",
    ).length;
    const completed = items.filter(
      (booking) => booking.status.toUpperCase() === "COMPLETED",
    ).length;
    return { today, pending, confirmed, completed };
  }, [items]);

  const selected =
    items.find((item) => item.id === selectedId) ?? focused ?? null;

  const weekDays = useMemo(() => {
    const start = startOfWeek(cursor, { weekStartsOn: 1 });
    return Array.from({ length: 7 }, (_, index) => addDays(start, index));
  }, [cursor]);

  const dateLabel =
    view === "week"
      ? `${format(startOfWeek(cursor, { weekStartsOn: 1 }), "d MMM", { locale: dateFnsLocale(locale) })} – ${format(endOfWeek(cursor, { weekStartsOn: 1 }), "d MMM yyyy", { locale: dateFnsLocale(locale) })}`
      : format(cursor, "d MMMM yyyy", { locale: dateFnsLocale(locale) });

  function openBooking(booking: Booking) {
    setSelectedId(booking.id);
    const base = initialView === "day" || initialView === "week" ? "/calendar" : "/bookings";
    router.replace(`${base}?bookingId=${encodeURIComponent(booking.id)}`);
  }

  function clearFocus() {
    setSelectedId(undefined);
    router.replace(initialView === "list" ? "/bookings" : "/calendar");
  }

  function resetFilters() {
    setStatus("");
    setSearch("");
    setCursor(startOfDay(new Date()));
  }

  function shiftDate(direction: -1 | 1) {
    if (view === "week") {
      setCursor((value) =>
        direction === 1 ? addWeeks(value, 1) : subWeeks(value, 1),
      );
      return;
    }
    setCursor((value) =>
      direction === 1 ? addDays(value, 1) : subDays(value, 1),
    );
  }

  const hasActiveFilters = Boolean(status || search.trim());
  const views: Array<{ id: BookingsViewMode; label: string; icon: typeof List }> = [
    { id: "list", label: "Список", icon: List },
    { id: "day", label: "День", icon: CalendarDays },
    { id: "week", label: "Неделя", icon: CalendarDays },
  ];

  return (
    <div className="space-y-5">
      <header className="flex flex-wrap items-end justify-between gap-3">
        <div className="space-y-1">
          <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground sm:text-3xl">
            Бронирования
          </h1>
          <p className="m-0 text-sm text-muted-foreground">
            Управляйте предстоящими и прошедшими бронированиями.
          </p>
        </div>
      </header>

      <BookingSummary
        today={summary.today}
        pending={summary.pending}
        confirmed={summary.confirmed}
        completed={summary.completed}
      />

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="space-y-3 p-3 sm:p-4">
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            <div className="relative w-full lg:max-w-[340px]">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Поиск по клиенту, коду или услуге"
                className="h-11 rounded-xl pl-9"
                aria-label="Поиск бронирований"
              />
            </div>

            <div
              className="grid w-full grid-cols-3 gap-1 rounded-xl bg-muted/50 p-1 lg:max-w-[320px]"
              role="tablist"
              aria-label="Режим просмотра"
            >
              {views.map((item) => (
                <button
                  key={item.id}
                  type="button"
                  role="tab"
                  aria-selected={view === item.id}
                  className={cn(
                    "inline-flex h-10 items-center justify-center gap-1.5 rounded-lg px-2 text-sm font-medium transition-colors",
                    view === item.id
                      ? "bg-background text-foreground shadow-sm"
                      : "text-muted-foreground hover:text-foreground",
                  )}
                  onClick={() => setView(item.id)}
                >
                  <item.icon className="h-3.5 w-3.5" aria-hidden />
                  <span className="hidden sm:inline">{item.label}</span>
                  <span className="sm:hidden">{item.label.slice(0, 1)}</span>
                </button>
              ))}
            </div>
          </div>

          <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
            <div className="flex flex-wrap items-center gap-2">
              <Button
                type="button"
                variant="outline"
                size="icon"
                className="h-10 w-10 rounded-xl"
                aria-label="Предыдущий период"
                onClick={() => shiftDate(-1)}
              >
                <ChevronLeft className="h-4 w-4" aria-hidden />
              </Button>
              <Button
                type="button"
                variant="outline"
                className="h-10 w-auto min-w-[10rem] rounded-xl px-3"
              >
                <CalendarDays className="h-4 w-4" aria-hidden />
                {dateLabel}
              </Button>
              <Button
                type="button"
                variant="outline"
                size="icon"
                className="h-10 w-10 rounded-xl"
                aria-label="Следующий период"
                onClick={() => shiftDate(1)}
              >
                <ChevronRight className="h-4 w-4" aria-hidden />
              </Button>
              <Button
                type="button"
                variant="ghost"
                className="h-10 w-auto rounded-xl px-3"
                onClick={() => setCursor(startOfDay(new Date()))}
              >
                Сегодня
              </Button>
            </div>

            <div className="flex items-center gap-2">
              <label className="sr-only" htmlFor="booking-status-filter">
                Статус
              </label>
              <select
                id="booking-status-filter"
                value={status}
                onChange={(event) => setStatus(event.target.value)}
                className={cn(
                  "auth-input h-10 min-w-[12rem] rounded-xl border border-border bg-background px-3 text-sm text-foreground outline-none focus-visible:border-ring focus-visible:ring-2 focus-visible:ring-ring/20",
                  status && "border-primary/40",
                )}
              >
                {BOOKING_STATUS_FILTERS.map((option) => (
                  <option key={option.value || "all"} value={option.value}>
                    {option.label}
                  </option>
                ))}
              </select>
            </div>
          </div>
        </div>

        <Separator />

        <div className="p-3 sm:p-4">
          {query.isLoading ? (
            <div className="space-y-3" aria-busy="true" aria-live="polite">
              <div className="flex items-center gap-2 text-sm text-muted-foreground">
                <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
                Загрузка бронирований…
              </div>
              {Array.from({ length: 5 }).map((_, index) => (
                <div
                  key={index}
                  className="h-16 animate-pulse rounded-xl bg-muted"
                />
              ))}
            </div>
          ) : null}

          {query.error ? (
            <Alert className="rounded-xl">
              <p className="m-0 font-medium">Не удалось загрузить бронирования</p>
              <p className="mt-1 m-0 text-sm opacity-90">
                Проверьте соединение и повторите попытку.
              </p>
              <Button
                type="button"
                variant="outline"
                className="mt-3 h-10 w-auto rounded-xl px-4"
                onClick={() => void query.refetch()}
              >
                Повторить
              </Button>
            </Alert>
          ) : null}

          {!query.isLoading && !query.error ? (
            <div className="space-y-4">
              {selected ? (
                <BookingDetailCard
                  booking={selected}
                  enabled={enabled}
                  pending={action.isPending}
                  onStatusChange={(next) =>
                    action.mutate({ id: selected.id, status: next })
                  }
                  onClose={clearFocus}
                />
              ) : null}

              {!filtered.length ? (
                <BookingsEmptyState
                  filtered={hasActiveFilters || view !== "list"}
                  onReset={resetFilters}
                />
              ) : null}

              {filtered.length && view === "list" ? (
                <>
                  <div className="hidden md:block">
                    <div className="overflow-hidden rounded-xl border border-border">
                      <table className="w-full min-w-0 table-fixed border-collapse text-left">
                        <thead className="bg-muted/40">
                          <tr className="border-b border-border text-xs font-medium uppercase tracking-wide text-muted-foreground">
                            <th className="px-4 py-3 font-medium sm:px-5 w-[18%]">
                              Дата и время
                            </th>
                            <th className="px-4 py-3 font-medium sm:px-5 w-[28%]">
                              Клиент
                            </th>
                            <th className="hidden px-4 py-3 font-medium md:table-cell sm:px-5 w-[18%]">
                              Код
                            </th>
                            <th className="px-4 py-3 font-medium sm:px-5 w-[16%]">
                              Статус
                            </th>
                            <th className="px-4 py-3 font-medium sm:px-5 w-[20%]">
                              <span className="sr-only">Действия</span>
                            </th>
                          </tr>
                        </thead>
                        <tbody>
                          {filtered.map((booking) => (
                            <BookingTableRow
                              key={booking.id}
                              booking={booking}
                              selected={selected?.id === booking.id}
                              enabled={enabled}
                              pending={action.isPending}
                              onOpen={() => openBooking(booking)}
                              onStatusChange={(next) =>
                                action.mutate({ id: booking.id, status: next })
                              }
                            />
                          ))}
                        </tbody>
                      </table>
                    </div>
                  </div>
                  <div className="space-y-2 md:hidden">
                    {filtered.map((booking) => (
                      <BookingMobileCard
                        key={booking.id}
                        booking={booking}
                        selected={selected?.id === booking.id}
                        enabled={enabled}
                        pending={action.isPending}
                        onOpen={() => openBooking(booking)}
                        onStatusChange={(next) =>
                          action.mutate({ id: booking.id, status: next })
                        }
                      />
                    ))}
                  </div>
                  <p className="m-0 text-xs text-muted-foreground">
                    Показано {filtered.length} из {items.length}
                  </p>
                </>
              ) : null}

              {filtered.length && view === "day" ? (
                <BookingDayAgenda
                  day={cursor}
                  items={filtered}
                  selectedId={selected?.id}
                  enabled={enabled}
                  pending={action.isPending}
                  onOpen={openBooking}
                  onStatusChange={(booking, next) =>
                    action.mutate({ id: booking.id, status: next })
                  }
                />
              ) : null}

              {view === "week" ? (
                <BookingWeekGrid
                  days={weekDays}
                  items={items.filter(
                    (booking) =>
                      matchesSearch(booking, search) &&
                      (!status ||
                        (status === "CANCELLED"
                          ? ["CANCELLED", "CANCELLED_BY_CUSTOMER", "REJECTED"].includes(
                              booking.status.toUpperCase(),
                            )
                          : booking.status.toUpperCase() === status)),
                  )}
                  selectedId={selected?.id}
                  onOpen={openBooking}
                  onSelectDay={(day) => {
                    setCursor(startOfDay(day));
                    setView("day");
                  }}
                />
              ) : null}
            </div>
          ) : null}
        </div>
      </Card>
    </div>
  );
}
