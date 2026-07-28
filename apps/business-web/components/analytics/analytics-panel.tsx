"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import {
  endOfMonth,
  format,
  startOfMonth,
  subDays,
  subMonths,
} from "date-fns";
import {
  Bar,
  BarChart,
  CartesianGrid,
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import {
  CalendarRange,
  ChartNoAxesCombined,
  Download,
  Info,
  Lightbulb,
} from "lucide-react";
import Link from "next/link";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  SegmentedControl,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { Button, Card } from "@/components/ui";
import { apiFetch, type BusinessAnalytics } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  exportAnalyticsCsv,
  exportAnalyticsExcel,
  exportAnalyticsPdf,
} from "@/lib/analytics-export";
import { formatCurrencyFromMinorUnits } from "@/lib/format-business";
import { dateFnsLocale, useLocale, useT } from "@/lib/i18n";

type TabId = "overview" | "catalog";
type ChartMetric = "bookings" | "revenue" | "impressions";
type RangePreset = "7" | "30" | "month" | "prevMonth" | "custom";

function iso(date: Date) {
  return format(date, "yyyy-MM-dd");
}

function rangeLabel(from: string, to: string, locale: import("@/lib/i18n").AppLocale) {
  try {
    return `${format(new Date(from), "d MMMM", { locale: dateFnsLocale(locale) })} – ${format(new Date(to), "d MMMM yyyy", { locale: dateFnsLocale(locale) })}`;
  } catch {
    return `${from} – ${to}`;
  }
}

function pct(part: number, whole: number) {
  if (!whole) return null;
  return (part / whole) * 100;
}

function MetricCard({
  label,
  value,
  hint,
  tip,
}: {
  label: string;
  value: string;
  hint?: string;
  tip?: string;
}) {
  return (
    <Card className="rounded-2xl border-border p-4 shadow-sm">
      <div className="flex items-start justify-between gap-2">
        <p className="m-0 text-sm text-muted-foreground">{label}</p>
        {tip ? (
          <span title={tip} className="text-muted-foreground">
            <Info className="h-3.5 w-3.5" aria-hidden />
            <span className="sr-only">{tip}</span>
          </span>
        ) : null}
      </div>
      <p className="m-0 mt-2 text-2xl font-semibold tracking-tight text-foreground">
        {value}
      </p>
      {hint ? (
        <p className="m-0 mt-1 text-xs text-muted-foreground">{hint}</p>
      ) : null}
    </Card>
  );
}

export function AnalyticsPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const businessId = useBusiness().activeBusinessId;
  const [tab, setTab] = useState<TabId>("overview");
  const [preset, setPreset] = useState<RangePreset>("30");
  const [from, setFrom] = useState(iso(subDays(new Date(), 29)));
  const [to, setTo] = useState(iso(new Date()));
  const [chartMetric, setChartMetric] = useState<ChartMetric>("bookings");
  const [exportOpen, setExportOpen] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [exportError, setExportError] = useState("");
  const exportRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const now = new Date();
    if (preset === "7") {
      setFrom(iso(subDays(now, 6)));
      setTo(iso(now));
    } else if (preset === "30") {
      setFrom(iso(subDays(now, 29)));
      setTo(iso(now));
    } else if (preset === "month") {
      setFrom(iso(startOfMonth(now)));
      setTo(iso(now));
    } else if (preset === "prevMonth") {
      const prev = subMonths(now, 1);
      setFrom(iso(startOfMonth(prev)));
      setTo(iso(endOfMonth(prev)));
    }
  }, [preset]);

  useEffect(() => {
    if (!exportOpen) return;
    const onDown = (event: MouseEvent) => {
      if (!exportRef.current?.contains(event.target as Node)) {
        setExportOpen(false);
      }
    };
    window.addEventListener("mousedown", onDown);
    return () => window.removeEventListener("mousedown", onDown);
  }, [exportOpen]);

  const query = useQuery({
    queryKey: ["business", businessId, "analytics", from, to],
    queryFn: () =>
      apiFetch<BusinessAnalytics>(
        `/businesses/${businessId}/analytics?from=${encodeURIComponent(from)}&to=${encodeURIComponent(to)}`,
      ),
    enabled: enabled && !!businessId,
  });

  const data = query.data;

  const chartData = useMemo(() => {
    if (!data) return [];
    if (chartMetric === "impressions") {
      return (data.series.engagement ?? []).map((row) => ({
        day: row.day,
        label: format(new Date(row.day), "d MMM", { locale: dateFnsLocale(locale) }),
        value: Number(row.impressions ?? 0),
      }));
    }
    return (data.series.bookings ?? []).map((row) => ({
      day: row.day,
      label: format(new Date(row.day), "d MMM", { locale: dateFnsLocale(locale) }),
      value:
        chartMetric === "revenue"
          ? Number(row.revenueMinor ?? 0) / 100
          : Number(row.bookings ?? 0),
    }));
  }, [data, chartMetric]);

  const hasSignal = Boolean(
    data &&
      (data.bookings > 0 ||
        data.impressions > 0 ||
        data.clicks > 0 ||
        data.revenueMinor > 0),
  );

  const insights = useMemo(() => {
    if (!data) return [];
    const rows: Array<{
      id: string;
      title: string;
      evidence: string;
      href: string;
      action: string;
    }> = [];

    if (data.impressions >= 20 && data.bookings <= 2) {
      rows.push({
        id: "coupon",
        title: "Создайте первое предложение",
        evidence: `За период ${data.impressions} показов каталога и только ${data.bookings} бронирований.`,
        href: "/coupons",
        action: "Создать купон",
      });
    }
    if (data.completed >= 5 && data.reviews < Math.max(1, Math.floor(data.completed / 4))) {
      rows.push({
        id: "reviews",
        title: "Соберите больше отзывов",
        evidence: `Завершено ${data.completed} визитов, получено ${data.reviews} отзывов.`,
        href: "/customers",
        action: "Открыть клиентов",
      });
    }
    if (data.bookings === 0) {
      rows.push({
        id: "services",
        title: "Добавьте услугу для бронирования",
        evidence: "Без активных услуг клиенты не смогут записаться.",
        href: "/services",
        action: "Открыть услуги",
      });
    }
    for (const tip of data.insights ?? []) {
      if (rows.length >= 4) break;
      rows.push({
        id: tip.id,
        title: tip.title,
        evidence: tip.detail,
        href: "/catalog",
        action: "Открыть каталог",
      });
    }
    return rows;
  }, [data]);

  async function runExport(kind: "csv" | "xlsx" | "pdf") {
    if (!data) return;
    setExporting(true);
    setExportError("");
    try {
      if (kind === "csv") exportAnalyticsCsv(data);
      if (kind === "xlsx") await exportAnalyticsExcel(data);
      if (kind === "pdf") await exportAnalyticsPdf(data);
      setExportOpen(false);
    } catch (error) {
      setExportError(
        error instanceof Error ? error.message : "Не удалось экспортировать",
      );
    } finally {
      setExporting(false);
    }
  }

  const avgCheck =
    data && data.completed > 0
      ? formatCurrencyFromMinorUnits(
          Math.round(data.revenueMinor / data.completed),
          data.currency,
        )
      : "—";

  const conversion =
    data && data.impressions > 0
      ? `${((data.bookings / data.impressions) * 100).toFixed(1)}%`
      : "—";

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.analytics.title")}
        description={t("pages.analytics.subtitle")}
        actions={
          <div className="relative" ref={exportRef}>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              disabled={!data || exporting}
              onClick={() => setExportOpen((value) => !value)}
            >
              <Download className="h-4 w-4" aria-hidden />
              {exporting ? "Экспорт…" : "Экспортировать"}
            </Button>
            {exportOpen ? (
              <div className="absolute right-0 top-full z-20 mt-2 w-44 overflow-hidden rounded-xl border border-border bg-card p-1 shadow-lg">
                {(
                  [
                    ["csv", "CSV"],
                    ["xlsx", "Excel"],
                    ["pdf", "PDF"],
                  ] as const
                ).map(([id, label]) => (
                  <button
                    key={id}
                    type="button"
                    className="flex w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-muted"
                    onClick={() => void runExport(id)}
                  >
                    {label}
                  </button>
                ))}
              </div>
            ) : null}
          </div>
        }
      />

      <Card className="rounded-2xl border-border p-3 shadow-sm sm:p-4">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <div className="flex items-center gap-2 text-sm text-muted-foreground">
            <CalendarRange className="h-4 w-4" aria-hidden />
            <span>{rangeLabel(from, to, locale)}</span>
          </div>
          <SegmentedControl
            value={preset}
            onChange={setPreset}
            className="w-full overflow-x-auto lg:w-auto"
            options={[
              { id: "7", label: "7 дней" },
              { id: "30", label: "30 дней" },
              { id: "month", label: "Этот месяц" },
              { id: "prevMonth", label: "Прошлый" },
              { id: "custom", label: "Период" },
            ]}
          />
        </div>
        {preset === "custom" ? (
          <div className="mt-3 grid gap-2 sm:grid-cols-2 sm:max-w-md">
            <input
              type="date"
              value={from}
              onChange={(event) => setFrom(event.target.value)}
              className="h-10 rounded-xl border border-border bg-background px-3 text-sm"
              aria-label="Дата начала"
            />
            <input
              type="date"
              value={to}
              min={from}
              onChange={(event) => setTo(event.target.value)}
              className="h-10 rounded-xl border border-border bg-background px-3 text-sm"
              aria-label="Дата окончания"
            />
          </div>
        ) : null}
        {exportError ? (
          <p className="mt-2 text-sm text-destructive">{exportError}</p>
        ) : null}
      </Card>

      <SegmentedControl
        value={tab}
        onChange={setTab}
        options={[
          { id: "overview", label: "Обзор" },
          { id: "catalog", label: "Каталог" },
        ]}
      />

      {query.isLoading ? <TableSkeleton rows={6} /> : null}
      {query.isError ? (
        <ErrorState
          message={
            query.error instanceof Error
              ? query.error.message
              : "Не удалось загрузить аналитику."
          }
          onRetry={() => void query.refetch()}
        />
      ) : null}

      {!query.isLoading && !query.isError && data && !hasSignal ? (
        <Card className="rounded-2xl border-border shadow-sm">
          <EmptyState
            icon={ChartNoAxesCombined}
            title="Недостаточно данных"
            description="Аналитика появится после первых просмотров и бронирований."
            actionLabel="Открыть услуги"
            onAction={() => {
              window.location.href = "/services";
            }}
          />
        </Card>
      ) : null}

      {!query.isLoading && !query.isError && data && hasSignal ? (
        <>
          {tab === "overview" ? (
            <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
              <MetricCard
                label="Бронирования"
                value={String(data.bookings)}
                hint={`${data.completed} завершённых`}
                tip="Количество созданных бронирований за период."
              />
              <MetricCard
                label="Завершённые визиты"
                value={String(data.completed)}
                tip="Визиты со статусом «завершено»."
              />
              <MetricCard
                label="Выручка"
                value={formatCurrencyFromMinorUnits(
                  data.revenueMinor,
                  data.currency,
                )}
                hint={`${data.completed} завершённых визитов`}
                tip="Сумма завершённых бронирований."
              />
              <MetricCard
                label="Средний чек"
                value={avgCheck}
                tip="Выручка, делённая на число завершённых визитов."
              />
              <MetricCard
                label="Конверсия в бронирование"
                value={conversion}
                tip="Доля просмотров каталога, завершившихся бронированием."
              />
              <MetricCard
                label="Сообщения"
                value={String(data.messages)}
                tip="Диалоги и сообщения за период."
              />
            </div>
          ) : (
            <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
              <MetricCard label="Показы" value={String(data.impressions)} tip="Сколько раз карточку или каталог увидели." />
              <MetricCard label="Клики" value={String(data.clicks)} />
              <MetricCard
                label="CTR"
                value={`${(data.ctr * 100).toFixed(1)}%`}
                tip="Доля кликов от показов."
              />
              <MetricCard label="Отзывы" value={String(data.reviews)} />
              <MetricCard label="Лайки" value={String(data.likes)} />
              <MetricCard label="В избранном" value={String(data.favorites)} />
              <MetricCard
                label="Средняя оценка"
                value={data.avgRating ? data.avgRating.toFixed(1) : "—"}
              />
              <MetricCard
                label="Купоны"
                value={String(data.couponsRedeemed)}
              />
            </div>
          )}

          <div className="grid gap-4 xl:grid-cols-[1.4fr_1fr]">
            <Card className="rounded-2xl border-border p-4 shadow-sm">
              <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
                <h2 className="m-0 text-base font-semibold text-foreground">
                  Динамика
                </h2>
                <SegmentedControl
                  value={chartMetric}
                  onChange={setChartMetric}
                  options={[
                    { id: "bookings", label: "Бронирования" },
                    { id: "revenue", label: "Выручка" },
                    { id: "impressions", label: "Показы" },
                  ]}
                />
              </div>
              <div className="h-64 w-full" role="img" aria-label="График динамики">
                <ResponsiveContainer width="100%" height="100%">
                  {chartMetric === "bookings" ? (
                    <BarChart data={chartData}>
                      <CartesianGrid strokeDasharray="3 3" className="stroke-border" />
                      <XAxis dataKey="label" tick={{ fontSize: 11 }} />
                      <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                      <Tooltip
                        formatter={(value: number) => [value, "Бронирования"]}
                      />
                      <Bar
                        dataKey="value"
                        fill="hsl(var(--primary))"
                        radius={[6, 6, 0, 0]}
                      />
                    </BarChart>
                  ) : (
                    <LineChart data={chartData}>
                      <CartesianGrid strokeDasharray="3 3" className="stroke-border" />
                      <XAxis dataKey="label" tick={{ fontSize: 11 }} />
                      <YAxis tick={{ fontSize: 11 }} />
                      <Tooltip />
                      <Line
                        type="monotone"
                        dataKey="value"
                        stroke="hsl(var(--primary))"
                        strokeWidth={2}
                        dot={false}
                      />
                    </LineChart>
                  )}
                </ResponsiveContainer>
              </div>
              <p className="sr-only">
                {chartData
                  .map((row) => `${row.label}: ${row.value}`)
                  .join("; ")}
              </p>
            </Card>

            <Card className="rounded-2xl border-border p-4 shadow-sm">
              <h2 className="m-0 text-base font-semibold text-foreground">
                Воронка
              </h2>
              <ul className="mt-4 space-y-3">
                {(
                  [
                    ["Показы", data.funnel.impressions],
                    ["Клики", data.funnel.clicks],
                    ["Сохранения", data.funnel.favoritesOrLikes],
                    ["Бронирования", data.funnel.bookings],
                  ] as const
                ).map(([label, value], index, arr) => {
                  const prev = index === 0 ? value : arr[index - 1][1];
                  const top = arr[0][1] || 1;
                  const stepPct = pct(value, prev);
                  const ofTop = pct(value, top) ?? 0;
                  return (
                    <li key={label}>
                      <div className="mb-1 flex items-center justify-between gap-2 text-sm">
                        <span className="font-medium text-foreground">{label}</span>
                        <span className="text-muted-foreground">
                          {value}
                          {index > 0 && stepPct != null
                            ? ` · ${stepPct.toFixed(1)}%`
                            : ""}
                        </span>
                      </div>
                      <div className="h-2 overflow-hidden rounded-full bg-muted">
                        <div
                          className="h-full rounded-full bg-primary/80"
                          style={{ width: `${Math.max(4, ofTop)}%` }}
                        />
                      </div>
                    </li>
                  );
                })}
              </ul>
            </Card>
          </div>

          {insights.length > 0 ? (
            <div className="space-y-3">
              <h2 className="m-0 text-base font-semibold text-foreground">
                Рекомендации
              </h2>
              <div className="grid gap-3 lg:grid-cols-2">
                {insights.map((item) => (
                  <Card
                    key={item.id}
                    className="rounded-2xl border-border p-4 shadow-sm"
                  >
                    <div className="flex items-start gap-3">
                      <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
                        <Lightbulb className="h-4 w-4 text-muted-foreground" aria-hidden />
                      </span>
                      <div className="min-w-0 flex-1">
                        <p className="m-0 text-sm font-semibold text-foreground">
                          {item.title}
                        </p>
                        <p className="mt-1 text-sm text-muted-foreground">
                          {item.evidence}
                        </p>
                        <Link
                          href={item.href}
                          className="mt-3 inline-flex h-9 items-center rounded-lg border border-border px-3 text-sm font-medium text-foreground no-underline hover:bg-muted"
                        >
                          {item.action}
                        </Link>
                      </div>
                    </div>
                  </Card>
                ))}
              </div>
            </div>
          ) : null}
        </>
      ) : null}
    </div>
  );
}
