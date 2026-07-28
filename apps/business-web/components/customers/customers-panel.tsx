"use client";

import { useMemo, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { format } from "date-fns";
import { MessageSquare, Search, Users } from "lucide-react";
import { useRouter } from "next/navigation";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  SegmentedControl,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { DetailSheet } from "@/components/shared/detail-sheet";
import { Button, Card, Input } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  customerActivityLabel,
  customerActivityTone,
  deriveCustomerActivity,
  normalizeCustomer,
  type BusinessCustomer,
} from "@/lib/business-entities";
import { bookingsCountLabel } from "@/lib/format-relative";
import { dateFnsLocale, useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type ActivityFilter = "all" | "new" | "active" | "regular" | "inactive";
type SortMode = "latest" | "bookings";

export function CustomersPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const businessId = useBusiness().activeBusinessId;
  const router = useRouter();
  const [search, setSearch] = useState("");
  const [activity, setActivity] = useState<ActivityFilter>("all");
  const [sort, setSort] = useState<SortMode>("latest");
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const query = useQuery({
    queryKey: ["business", businessId, "customers"],
    queryFn: () =>
      apiFetch<Record<string, unknown>[]>(
        `/businesses/${businessId}/customers`,
      ),
    enabled: enabled && !!businessId,
  });

  const customers = useMemo(() => {
    const rows = Array.isArray(query.data) ? query.data : [];
    return rows
      .map((row) => normalizeCustomer(row))
      .filter((row): row is BusinessCustomer => Boolean(row));
  }, [query.data]);

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return customers
      .filter((customer) => {
        if (needle) {
          const haystack = `${customer.name} ${customer.email ?? ""} ${customer.phone ?? ""}`.toLowerCase();
          if (!haystack.includes(needle)) return false;
        }
        if (activity !== "all" && deriveCustomerActivity(customer) !== activity) {
          return false;
        }
        return true;
      })
      .slice()
      .sort((a, b) => {
        if (sort === "bookings") {
          return b.bookingsCount - a.bookingsCount;
        }
        const aTime = a.lastBookingAt
          ? new Date(a.lastBookingAt).getTime()
          : 0;
        const bTime = b.lastBookingAt
          ? new Date(b.lastBookingAt).getTime()
          : 0;
        return bTime - aTime;
      });
  }, [customers, search, activity, sort]);

  const selected =
    customers.find((customer) => customer.id === selectedId) ?? null;

  const hasFilters = Boolean(search.trim() || activity !== "all");

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.customers.title")}
        description={t("pages.customers.subtitle")}
      />

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="space-y-3 border-b border-border p-3 sm:p-4">
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            <div className="relative w-full lg:max-w-[340px]">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Поиск по имени или email"
                className="h-11 rounded-xl pl-9"
                aria-label="Поиск клиентов"
              />
            </div>
            <SegmentedControl
              value={sort}
              onChange={setSort}
              options={[
                { id: "latest", label: "По дате" },
                { id: "bookings", label: "По броням" },
              ]}
            />
          </div>
          <SegmentedControl
            value={activity}
            onChange={setActivity}
            className="w-full overflow-x-auto sm:w-auto"
            options={[
              { id: "all", label: "Все" },
              { id: "new", label: "Новые" },
              { id: "active", label: "Активные" },
              { id: "regular", label: "Постоянные" },
              { id: "inactive", label: "Неактивные" },
            ]}
          />
        </div>

        {query.isLoading ? <TableSkeleton /> : null}

        {query.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                query.error instanceof Error
                  ? query.error.message
                  : "Не удалось загрузить клиентов."
              }
              onRetry={() => void query.refetch()}
            />
          </div>
        ) : null}

        {!query.isLoading && !query.isError && customers.length === 0 ? (
          <EmptyState
            icon={Users}
            title="Клиентов пока нет"
            description="Клиенты появятся здесь после первого бронирования или сообщения."
          />
        ) : null}

        {!query.isLoading &&
        !query.isError &&
        customers.length > 0 &&
        filtered.length === 0 ? (
          <EmptyState
            icon={Search}
            title="Ничего не найдено"
            description="Измените фильтры или поисковый запрос."
            actionLabel={hasFilters ? "Сбросить фильтры" : undefined}
            onAction={
              hasFilters
                ? () => {
                    setSearch("");
                    setActivity("all");
                  }
                : undefined
            }
          />
        ) : null}

        {!query.isLoading && !query.isError && filtered.length > 0 ? (
          <>
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full min-w-[720px] border-collapse text-left text-sm">
                <thead>
                  <tr className="border-b border-border text-xs uppercase tracking-wide text-muted-foreground">
                    <th className="px-4 py-3 font-medium">Клиент</th>
                    <th className="px-4 py-3 font-medium">Контакты</th>
                    <th className="px-4 py-3 font-medium">Бронирования</th>
                    <th className="px-4 py-3 font-medium">Последнее</th>
                    <th className="px-4 py-3 font-medium">Статус</th>
                    <th className="px-4 py-3 font-medium">
                      <span className="sr-only">Действия</span>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {filtered.map((customer) => {
                    const state = deriveCustomerActivity(customer);
                    return (
                      <tr
                        key={customer.id}
                        className="border-b border-border last:border-0 hover:bg-muted/40"
                      >
                        <td className="px-4 py-3">
                          <button
                            type="button"
                            className="flex items-center gap-3 text-left"
                            onClick={() => setSelectedId(customer.id)}
                          >
                            <InitialsAvatar name={customer.name} size="sm" />
                            <span className="font-medium text-foreground">
                              {customer.name}
                            </span>
                          </button>
                        </td>
                        <td className="px-4 py-3 text-muted-foreground">
                          <div className="space-y-0.5">
                            <div>{customer.email || "—"}</div>
                            {customer.phone ? <div>{customer.phone}</div> : null}
                          </div>
                        </td>
                        <td className="px-4 py-3 text-foreground">
                          {bookingsCountLabel(customer.bookingsCount, locale)}
                        </td>
                        <td className="px-4 py-3 text-muted-foreground">
                          {customer.lastBookingAt
                            ? format(new Date(customer.lastBookingAt), "d MMMM yyyy", {
                                locale: dateFnsLocale(locale),
                              })
                            : "—"}
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge tone={customerActivityTone(state)}>
                            {customerActivityLabel(state)}
                          </StatusBadge>
                        </td>
                        <td className="px-4 py-3">
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            className="h-9 w-auto"
                            onClick={() => setSelectedId(customer.id)}
                          >
                            Открыть
                          </Button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            <div className="space-y-2 p-3 md:hidden">
              {filtered.map((customer) => {
                const state = deriveCustomerActivity(customer);
                return (
                  <button
                    key={customer.id}
                    type="button"
                    className={cn(
                      "flex w-full items-start gap-3 rounded-xl border border-border bg-background p-3 text-left transition-colors hover:bg-muted/50",
                    )}
                    onClick={() => setSelectedId(customer.id)}
                  >
                    <InitialsAvatar name={customer.name} />
                    <span className="min-w-0 flex-1">
                      <span className="flex items-center justify-between gap-2">
                        <span className="truncate font-medium text-foreground">
                          {customer.name}
                        </span>
                        <StatusBadge tone={customerActivityTone(state)}>
                          {customerActivityLabel(state)}
                        </StatusBadge>
                      </span>
                      <span className="mt-1 block truncate text-sm text-muted-foreground">
                        {customer.email || "Без email"}
                      </span>
                      <span className="mt-1 block text-sm text-muted-foreground">
                        {bookingsCountLabel(customer.bookingsCount, locale)}
                        {customer.lastBookingAt
                          ? ` · ${format(new Date(customer.lastBookingAt), "d MMM yyyy", { locale: dateFnsLocale(locale) })}`
                          : ""}
                      </span>
                    </span>
                  </button>
                );
              })}
            </div>
          </>
        ) : null}
      </Card>

      <DetailSheet
        open={Boolean(selected)}
        onClose={() => setSelectedId(null)}
        title={selected?.name ?? "Клиент"}
        description="Сводка по взаимодействиям"
        footer={
          selected ? (
            <div className="flex flex-wrap gap-2">
              <Button
                type="button"
                className="h-10 w-auto"
                onClick={() => router.push("/messages")}
              >
                <MessageSquare className="h-4 w-4" aria-hidden />
                Сообщения
              </Button>
              <Button
                type="button"
                variant="outline"
                className="h-10 w-auto"
                onClick={() => router.push("/bookings")}
              >
                Бронирования
              </Button>
            </div>
          ) : null
        }
      >
        {selected ? (
          <div className="space-y-5">
            <div className="flex items-center gap-3">
              <InitialsAvatar name={selected.name} size="lg" />
              <div className="min-w-0">
                <p className="m-0 font-semibold text-foreground">{selected.name}</p>
                <p className="m-0 mt-1 text-sm text-muted-foreground">
                  {customerActivityLabel(deriveCustomerActivity(selected))}
                </p>
              </div>
            </div>

            <dl className="grid gap-3 text-sm">
              <div>
                <dt className="text-muted-foreground">Email</dt>
                <dd className="m-0 mt-0.5 text-foreground">
                  {selected.email || "—"}
                </dd>
              </div>
              {selected.phone ? (
                <div>
                  <dt className="text-muted-foreground">Телефон</dt>
                  <dd className="m-0 mt-0.5 text-foreground">{selected.phone}</dd>
                </div>
              ) : null}
              <div>
                <dt className="text-muted-foreground">Бронирования</dt>
                <dd className="m-0 mt-0.5 text-foreground">
                  {bookingsCountLabel(selected.bookingsCount, locale)}
                </dd>
              </div>
              <div>
                <dt className="text-muted-foreground">Последнее бронирование</dt>
                <dd className="m-0 mt-0.5 text-foreground">
                  {selected.lastBookingAt
                    ? format(new Date(selected.lastBookingAt), "d MMMM yyyy, HH:mm", {
                        locale: dateFnsLocale(locale),
                      })
                    : "—"}
                </dd>
              </div>
            </dl>

            <p className="m-0 rounded-xl border border-border bg-muted/40 p-3 text-sm text-muted-foreground">
              Детальная история сообщений и купонов появится здесь, когда будут
              доступны отдельные API для профиля клиента.
            </p>
          </div>
        ) : null}
      </DetailSheet>
    </div>
  );
}
