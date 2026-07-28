"use client";

import { useMemo, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { MapPin, Search } from "lucide-react";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { Card, Input } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  normalizeLocation,
  type BusinessLocation,
} from "@/lib/business-entities";
import { guestCapacityLabel } from "@/lib/format-relative";
import { useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

function locationStatus(location: BusinessLocation): {
  label: string;
  tone: "success" | "warning" | "neutral";
} {
  if (!location.capacity || location.capacity <= 0) {
    return { label: "Не настроено", tone: "warning" };
  }
  return { label: "Доступно", tone: "success" };
}

function LocationCard({ location }: { location: BusinessLocation }) {
  const { locale } = useLocale();
  const status = locationStatus(location);

  return (
    <article className="rounded-xl border border-border bg-card p-4 shadow-sm">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <h2 className="m-0 truncate text-base font-semibold text-foreground">
            {location.name}
          </h2>
          {location.address ? (
            <p className="mt-1 flex items-start gap-1.5 text-sm text-muted-foreground">
              <MapPin className="mt-0.5 h-3.5 w-3.5 shrink-0" aria-hidden />
              <span>{location.address}</span>
            </p>
          ) : null}
        </div>
        <StatusBadge tone={status.tone}>{status.label}</StatusBadge>
      </div>

      <dl className="mt-4 grid gap-2 text-sm sm:grid-cols-2">
        <div>
          <dt className="text-muted-foreground">Вместимость</dt>
          <dd className="m-0 mt-0.5 font-medium text-foreground">
            {typeof location.capacity === "number"
              ? guestCapacityLabel(location.capacity, locale)
              : "Не указана"}
          </dd>
        </div>
        <div>
          <dt className="text-muted-foreground">Сегодня</dt>
          <dd className="m-0 mt-0.5 font-medium text-foreground">
            По расписанию бизнеса
          </dd>
        </div>
        {location.slotIntervalMinutes ? (
          <div>
            <dt className="text-muted-foreground">Интервал бронирования</dt>
            <dd className="m-0 mt-0.5 font-medium text-foreground">
              {location.slotIntervalMinutes} мин.
            </dd>
          </div>
        ) : null}
        {location.timezone ? (
          <div>
            <dt className="text-muted-foreground">Часовой пояс</dt>
            <dd className="m-0 mt-0.5 font-medium text-foreground">
              {location.timezone}
            </dd>
          </div>
        ) : null}
      </dl>
    </article>
  );
}

export function AvailabilityPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const businessId = useBusiness().activeBusinessId;
  const [search, setSearch] = useState("");

  const query = useQuery({
    queryKey: ["business", businessId, "locations"],
    queryFn: () =>
      apiFetch<Record<string, unknown>[]>(
        `/businesses/${businessId}/locations`,
      ),
    enabled: enabled && !!businessId,
  });

  const locations = useMemo(() => {
    const rows = Array.isArray(query.data) ? query.data : [];
    return rows
      .map((row) => normalizeLocation(row))
      .filter((row): row is BusinessLocation => Boolean(row));
  }, [query.data]);

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    if (!needle) return locations;
    return locations.filter(
      (location) =>
        location.name.toLowerCase().includes(needle) ||
        (location.address ?? "").toLowerCase().includes(needle),
    );
  }, [locations, search]);

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.availability.title")}
        description={t("pages.availability.subtitle")}
      />

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="border-b border-border p-3 sm:p-4">
          <div className="relative max-w-md">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
              aria-hidden
            />
            <Input
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              placeholder="Поиск площадки"
              className="h-11 rounded-xl pl-9"
              aria-label="Поиск площадки"
            />
          </div>
        </div>

        {query.isLoading ? <TableSkeleton rows={3} /> : null}

        {query.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                query.error instanceof Error
                  ? query.error.message
                  : "Не удалось загрузить площадки."
              }
              onRetry={() => void query.refetch()}
            />
          </div>
        ) : null}

        {!query.isLoading && !query.isError && locations.length === 0 ? (
          <EmptyState
            icon={MapPin}
            title="Площадки ещё не настроены"
            description="Добавьте зал, комнату или другую зону, которую клиенты смогут бронировать."
          />
        ) : null}

        {!query.isLoading &&
        !query.isError &&
        locations.length > 0 &&
        filtered.length === 0 ? (
          <EmptyState
            icon={Search}
            title="Ничего не найдено"
            description="Измените поисковый запрос."
            actionLabel="Сбросить"
            onAction={() => setSearch("")}
          />
        ) : null}

        {!query.isLoading && !query.isError && filtered.length > 0 ? (
          <div
            className={cn(
              "grid gap-3 p-3 sm:p-4",
              filtered.length === 1
                ? "grid-cols-1"
                : "sm:grid-cols-2 xl:grid-cols-3",
            )}
          >
            {filtered.map((location) => (
              <LocationCard key={location.id} location={location} />
            ))}
          </div>
        ) : null}
      </Card>
    </div>
  );
}
