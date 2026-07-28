import type { BusinessAnalytics } from "./api";

function downloadBlob(filename: string, blob: Blob) {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  URL.revokeObjectURL(url);
}

function kpiRows(data: BusinessAnalytics): Array<[string, string | number]> {
  return [
    ["from", data.from],
    ["to", data.to],
    ["bookings", data.bookings],
    ["completed", data.completed],
    ["today", data.today],
    ["revenueMinor", data.revenueMinor],
    ["currency", data.currency],
    ["likes", data.likes],
    ["favorites", data.favorites],
    ["reviews", data.reviews],
    ["avgRating", data.avgRating],
    ["messages", data.messages],
    ["couponsRedeemed", data.couponsRedeemed],
    ["impressions", data.impressions],
    ["clicks", data.clicks],
    ["converts", data.converts],
    ["ctr", data.ctr],
    ["funnel.impressions", data.funnel.impressions],
    ["funnel.clicks", data.funnel.clicks],
    ["funnel.favoritesOrLikes", data.funnel.favoritesOrLikes],
    ["funnel.bookings", data.funnel.bookings],
  ];
}

export function exportAnalyticsCsv(data: BusinessAnalytics) {
  const lines = ["metric,value", ...kpiRows(data).map(([k, v]) => `${k},${v}`)];
  if (data.insights.length) {
    lines.push("", "insight_id,severity,title,detail");
    for (const tip of data.insights) {
      lines.push(
        [tip.id, tip.severity, tip.title, tip.detail]
          .map((cell) => `"${String(cell).replaceAll('"', '""')}"`)
          .join(","),
      );
    }
  }
  downloadBlob(
    `analytics-${data.from}-${data.to}.csv`,
    new Blob([lines.join("\n")], { type: "text/csv;charset=utf-8" }),
  );
}

export async function exportAnalyticsExcel(data: BusinessAnalytics) {
  const xlsx = await import("xlsx");
  const book = xlsx.utils.book_new();
  const kpiSheet = xlsx.utils.aoa_to_sheet([
    ["metric", "value"],
    ...kpiRows(data),
  ]);
  xlsx.utils.book_append_sheet(book, kpiSheet, "KPIs");
  const bookingSheet = xlsx.utils.json_to_sheet(data.series.bookings);
  xlsx.utils.book_append_sheet(book, bookingSheet, "BookingsSeries");
  const engagementSheet = xlsx.utils.json_to_sheet(data.series.engagement);
  xlsx.utils.book_append_sheet(book, engagementSheet, "EngagementSeries");
  const insightsSheet = xlsx.utils.json_to_sheet(data.insights);
  xlsx.utils.book_append_sheet(book, insightsSheet, "Insights");
  xlsx.writeFile(book, `analytics-${data.from}-${data.to}.xlsx`);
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
    body: kpiRows(data).map(([k, v]) => [k, String(v)]),
  });
  const afterKpis = (doc as unknown as { lastAutoTable?: { finalY: number } })
    .lastAutoTable?.finalY ?? 40;
  if (data.insights.length) {
    autoTable(doc, {
      startY: afterKpis + 8,
      head: [["Совет", "Детали"]],
      body: data.insights.map((tip) => [tip.title, tip.detail]),
    });
  }
  doc.save(`analytics-${data.from}-${data.to}.pdf`);
}
