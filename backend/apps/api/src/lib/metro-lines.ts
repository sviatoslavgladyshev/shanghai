/** Metro line number parsing + color palette (any Chinese city with subway). */

export type MetroLineId = number;

/** Distinct badge colors keyed by line number (works across cities). */
export const DEFAULT_METRO_LINE_COLORS: Record<number, string> = {
  1: "#E3002B",
  2: "#86B81C",
  3: "#FFD100",
  4: "#4F2B85",
  5: "#A54322",
  6: "#D4026A",
  7: "#F3521B",
  8: "#009DD8",
  9: "#79C742",
  10: "#C6AFD4",
  11: "#871C2B",
  12: "#007A74",
  13: "#EF95CF",
  14: "#827A0B",
  15: "#BCA286",
  16: "#98D1C0",
  17: "#BC796F",
  18: "#C4984F",
  19: "#F5A623",
  20: "#5B8FF9",
  21: "#5AD8A6",
  22: "#6B6B6B",
  23: "#FF85C0",
  24: "#9270CA",
  25: "#FF9D4D",
  26: "#269A99",
  27: "#FF99C3",
  28: "#BDEFDB",
  29: "#BDD2FD",
  30: "#C2C8D5",
};

/** Optional Shanghai station fallback when AMap address has no line tokens. */
const SHANGHAI_STATION_LINES: Array<{ keys: string[]; lines: number[] }> = [
  { keys: ["east nanjing road", "nanjing east road", "南京东路"], lines: [2, 10] },
  { keys: ["west nanjing road", "nanjing west road", "南京西路"], lines: [2, 12, 13] },
  { keys: ["people's square", "peoples square", "人民广场"], lines: [1, 2, 8] },
  { keys: ["jingan temple", "jing'an temple", "静安寺"], lines: [2, 7] },
  { keys: ["lujiazui", "陆家嘴"], lines: [2] },
  { keys: ["yu garden", "yuyuan garden", "豫园"], lines: [10] },
  { keys: ["xintiandi", "新天地"], lines: [10, 13] },
  { keys: ["south shaanxi road", "陕西南路"], lines: [1, 10, 12] },
  { keys: ["zhongshan park", "中山公园"], lines: [2, 3, 4] },
  { keys: ["hongqiao railway station", "虹桥火车站"], lines: [2, 10, 17] },
  { keys: ["shanghai railway station", "上海火车站"], lines: [1, 3, 4] },
  { keys: ["century avenue", "世纪大道"], lines: [2, 4, 6, 9] },
  { keys: ["xujiahui", "徐家汇"], lines: [1, 9, 11] },
];

function normalizeStationKey(value: string): string {
  return value
    .toLowerCase()
    .replace(/metro\s*station/gi, "")
    .replace(/地铁站/g, "")
    .replace(/[''`]/g, "")
    .replace(/[^a-z0-9\u4e00-\u9fff]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/** Parse “2号线 / 地铁2号线 / Line 2 / L2” from AMap address or free text. */
export function parseMetroLineNumbers(text: string): number[] {
  if (!text.trim()) return [];
  const found = new Set<number>();
  for (const match of text.matchAll(/(?:地铁)?\s*(\d{1,2})\s*号线/g)) {
    const n = Number(match[1]);
    if (n >= 1 && n <= 30) found.add(n);
  }
  for (const match of text.matchAll(/\b(?:line|l)\s*(\d{1,2})\b/gi)) {
    const n = Number(match[1]);
    if (n >= 1 && n <= 30) found.add(n);
  }
  return [...found].sort((a, b) => a - b);
}

function lookupShanghaiStationLines(stationName: string): number[] {
  const key = normalizeStationKey(stationName);
  if (!key) return [];
  for (const row of SHANGHAI_STATION_LINES) {
    if (
      row.keys.some((candidate) => {
        const normalized = normalizeStationKey(candidate);
        return key.includes(normalized) || normalized.includes(key);
      })
    ) {
      return [...row.lines];
    }
  }
  return [];
}

/** Prefer AMap address tokens; fall back to Shanghai station table; then station text. */
export function resolveMetroLines(
  stationName: string,
  extraText?: string | null,
): number[] {
  const fromExtra = extraText ? parseMetroLineNumbers(extraText) : [];
  if (fromExtra.length) return fromExtra;
  const fromShanghai = lookupShanghaiStationLines(stationName);
  if (fromShanghai.length) return fromShanghai;
  return parseMetroLineNumbers(stationName);
}

export function lookupMetroLines(stationName: string): number[] {
  return resolveMetroLines(stationName);
}

export function metroLineColor(line: number): string {
  return DEFAULT_METRO_LINE_COLORS[line] ?? "#64748B";
}

/** @deprecated Use DEFAULT_METRO_LINE_COLORS */
export const SHANGHAI_METRO_LINE_COLORS = DEFAULT_METRO_LINE_COLORS;
