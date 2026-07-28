import type { BusinessAnalytics } from "./api";
import { formatCurrencyFromMinorUnits } from "./format-business";

function downloadBlob(filename: string, blob: Blob) {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  URL.revokeObjectURL(url);
}

function exportBasename(data: BusinessAnalytics) {
  return `ateno-analytics-${data.from}_${data.to}`;
}

function kpiRows(data: BusinessAnalytics): Array<[string, string]> {
  return [
    ["Период с", data.from],
    ["Период по", data.to],
    ["Бронирования", String(data.bookings)],
    ["Завершённые", String(data.completed)],
    ["Сегодня", String(data.today)],
    [
      "Выручка",
      formatCurrencyFromMinorUnits(data.revenueMinor, data.currency),
    ],
    ["Валюта", data.currency],
    ["Лайки", String(data.likes)],
    ["В избранном", String(data.favorites)],
    ["Отзывы", String(data.reviews)],
    ["Средняя оценка", String(data.avgRating)],
    ["Сообщения", String(data.messages)],
    ["Купоны погашены", String(data.couponsRedeemed)],
    ["Показы", String(data.impressions)],
    ["Клики", String(data.clicks)],
    ["Конверсии", String(data.converts)],
    ["CTR", `${(data.ctr * 100).toFixed(1)}%`],
    ["Воронка · показы", String(data.funnel.impressions)],
    ["Воронка · клики", String(data.funnel.clicks)],
    ["Воронка · сохранения", String(data.funnel.favoritesOrLikes)],
    ["Воронка · бронирования", String(data.funnel.bookings)],
  ];
}

export function exportAnalyticsCsv(data: BusinessAnalytics) {
  const lines = [
    "Метрика,Значение",
    ...kpiRows(data).map(
      ([k, v]) => `"${k.replaceAll('"', '""')}","${v.replaceAll('"', '""')}"`,
    ),
  ];
  if (data.insights.length) {
    lines.push("", "Рекомендация,Детали");
    for (const tip of data.insights) {
      lines.push(
        [tip.title, tip.detail]
          .map((cell) => `"${String(cell).replaceAll('"', '""')}"`)
          .join(","),
      );
    }
  }
  downloadBlob(
    `${exportBasename(data)}.csv`,
    new Blob([lines.join("\n")], { type: "text/csv;charset=utf-8" }),
  );
}

export async function exportAnalyticsExcel(data: BusinessAnalytics) {
  const xlsx = await import("xlsx");
  const book = xlsx.utils.book_new();
  const kpiSheet = xlsx.utils.aoa_to_sheet([
    ["Метрика", "Значение"],
    ...kpiRows(data),
  ]);
  xlsx.utils.book_append_sheet(book, kpiSheet, "Показатели");
  const bookingSheet = xlsx.utils.json_to_sheet(
    data.series.bookings.map((row) => ({
      Дата: row.day,
      Бронирования: row.bookings,
      Выручка: formatCurrencyFromMinorUnits(row.revenueMinor, data.currency),
    })),
  );
  xlsx.utils.book_append_sheet(book, bookingSheet, "Бронирования");
  const engagementSheet = xlsx.utils.json_to_sheet(
    data.series.engagement.map((row) => ({
      Дата: row.day,
      Показы: row.impressions,
      Клики: row.clicks,
      Конверсии: row.converts,
    })),
  );
  xlsx.utils.book_append_sheet(book, engagementSheet, "Вовлечённость");
  const insightsSheet = xlsx.utils.json_to_sheet(
    data.insights.map((tip) => ({
      Рекомендация: tip.title,
      Детали: tip.detail,
    })),
  );
  xlsx.utils.book_append_sheet(book, insightsSheet, "Рекомендации");
  xlsx.writeFile(book, `${exportBasename(data)}.xlsx`);
}

export async function exportAnalyticsPdf(data: BusinessAnalytics) {
  const [{ default: jsPDF }, autoTableMod] = await Promise.all([
    import("jspdf"),
    import("jspdf-autotable"),
  ]);
  const autoTable = autoTableMod.default;
  const doc = new jsPDF();
  doc.setFontSize(14);
  doc.text(`Аналитика ${data.from} — ${data.to}`, 14, 16);
  autoTable(doc, {
    startY: 22,
    head: [["Метрика", "Значение"]],
    body: kpiRows(data).map(([k, v]) => [k, v]),
  });
  const afterKpis =
    (doc as unknown as { lastAutoTable?: { finalY: number } }).lastAutoTable
      ?.finalY ?? 40;
  if (data.insights.length) {
    autoTable(doc, {
      startY: afterKpis + 8,
      head: [["Рекомендация", "Детали"]],
      body: data.insights.map((tip) => [tip.title, tip.detail]),
    });
  }
  doc.save(`${exportBasename(data)}.pdf`);
}
