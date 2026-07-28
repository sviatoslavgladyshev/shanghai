"use client";

import { useQuery } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { apiFetch, type BusinessAnalytics } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  exportAnalyticsCsv,
  exportAnalyticsExcel,
  exportAnalyticsPdf,
} from "@/lib/analytics-export";

function daysAgoIso(days: number): string {
  return new Date(Date.now() - days * 86_400_000).toISOString().slice(0, 10);
}

function todayIso(): string {
  return new Date().toISOString().slice(0, 10);
}

function formatMoney(minor: number, currency: string) {
  const value = (Number(minor) || 0) / 100;
  try {
    return new Intl.NumberFormat("ru-RU", {
      style: "currency",
      currency: currency || "CNY",
      maximumFractionDigits: 0,
    }).format(value);
  } catch {
    return `${value} ${currency || "CNY"}`;
  }
}

function SparkBars({
  values,
  label,
}: {
  values: number[];
  label: string;
}) {
  const max = Math.max(1, ...values);
  return (
    <div className="analytics-spark">
      <div className="analytics-spark-label">{label}</div>
      <div className="analytics-spark-bars" aria-hidden>
        {values.map((value, index) => (
          <span
            key={`${label}-${index}`}
            style={{ height: `${Math.max(8, (value / max) * 100)}%` }}
          />
        ))}
      </div>
    </div>
  );
}

export function AnalyticsPanel({ enabled }: { enabled: boolean }) {
  const id = useBusiness().activeBusinessId;
  const [from, setFrom] = useState(daysAgoIso(29));
  const [to, setTo] = useState(todayIso());
  const [exportError, setExportError] = useState("");

  const query = useQuery({
    queryKey: ["business", id, "analytics", from, to],
    queryFn: () =>
      apiFetch<BusinessAnalytics>(
        `/businesses/${id}/analytics?from=${encodeURIComponent(from)}&to=${encodeURIComponent(to)}`,
      ),
    enabled: enabled && !!id,
  });

  const data = query.data;
  const bookingSeries = useMemo(
    () => (data?.series.bookings ?? []).map((row) => Number(row.bookings ?? 0)),
    [data],
  );
  const impressionSeries = useMemo(
    () =>
      (data?.series.engagement ?? []).map((row) => Number(row.impressions ?? 0)),
    [data],
  );

  async function runExport(kind: "csv" | "xlsx" | "pdf") {
    if (!data) return;
    setExportError("");
    try {
      if (kind === "csv") exportAnalyticsCsv(data);
      if (kind === "xlsx") await exportAnalyticsExcel(data);
      if (kind === "pdf") await exportAnalyticsPdf(data);
    } catch (error) {
      setExportError(
        error instanceof Error ? error.message : "Не удалось экспортировать",
      );
    }
  }

  if (query.isLoading) {
    return (
      <section className="panel">
        <div className="empty">Загрузка аналитики…</div>
      </section>
    );
  }
  if (query.error) {
    return (
      <section className="panel">
        <p className="auth-alert error">{query.error.message}</p>
      </section>
    );
  }
  if (!data) {
    return (
      <section className="panel">
        <div className="empty">Нет данных за выбранный период.</div>
      </section>
    );
  }

  const kpis: Array<{ label: string; value: string }> = [
    { label: "Бронирования", value: String(data.bookings) },
    { label: "Завершено", value: String(data.completed) },
    {
      label: "Выручка",
      value: formatMoney(data.revenueMinor, data.currency),
    },
    { label: "CTR", value: `${(data.ctr * 100).toFixed(1)}%` },
    { label: "Показы", value: String(data.impressions) },
    { label: "Клики", value: String(data.clicks) },
    { label: "Лайки", value: String(data.likes) },
    { label: "Отзывы", value: String(data.reviews) },
  ];

  const funnel = [
    { label: "Показы", value: data.funnel.impressions },
    { label: "Клики", value: data.funnel.clicks },
    { label: "Лайки / сохранения", value: data.funnel.favoritesOrLikes },
    { label: "Бронирования", value: data.funnel.bookings },
  ];
  const funnelMax = Math.max(1, ...funnel.map((step) => step.value));

  return (
    <div className="analytics-layout">
      <section className="panel analytics-toolbar">
        <div>
          <h2>Период</h2>
          <p className="muted-line">
            Метрики каталога, воронка и советы по улучшению карточки.
          </p>
        </div>
        <div className="analytics-filters">
          <label>
            С
            <input
              className="input"
              type="date"
              value={from}
              onChange={(event) => setFrom(event.target.value)}
            />
          </label>
          <label>
            По
            <input
              className="input"
              type="date"
              value={to}
              onChange={(event) => setTo(event.target.value)}
            />
          </label>
          <div className="analytics-export">
            <button type="button" className="button secondary" onClick={() => runExport("csv")}>
              CSV
            </button>
            <button type="button" className="button secondary" onClick={() => runExport("xlsx")}>
              Excel
            </button>
            <button type="button" className="button secondary" onClick={() => runExport("pdf")}>
              PDF
            </button>
          </div>
        </div>
        {exportError ? <p className="auth-alert error">{exportError}</p> : null}
      </section>

      <div className="metrics">
        {kpis.map((kpi) => (
          <article key={kpi.label}>
            <span>{kpi.label}</span>
            <strong>{kpi.value}</strong>
          </article>
        ))}
      </div>

      <div className="analytics-grid">
        <section className="panel">
          <h2>Тренды</h2>
          <SparkBars values={bookingSeries} label="Бронирования по дням" />
          <SparkBars values={impressionSeries} label="Показы по дням" />
        </section>

        <section className="panel">
          <h2>Воронка</h2>
          <div className="analytics-funnel">
            {funnel.map((step) => (
              <div key={step.label} className="analytics-funnel-row">
                <div>
                  <strong>{step.label}</strong>
                  <span>{step.value}</span>
                </div>
                <div className="analytics-funnel-bar">
                  <span style={{ width: `${(step.value / funnelMax) * 100}%` }} />
                </div>
              </div>
            ))}
          </div>
        </section>
      </div>

      <section className="panel">
        <h2>Рекомендации</h2>
        {data.insights.length === 0 ? (
          <div className="empty">Пока нет срочных советов — показатели в норме.</div>
        ) : (
          <div className="analytics-insights">
            {data.insights.map((tip) => (
              <article key={tip.id} data-severity={tip.severity}>
                <strong>{tip.title}</strong>
                <p>{tip.detail}</p>
              </article>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
