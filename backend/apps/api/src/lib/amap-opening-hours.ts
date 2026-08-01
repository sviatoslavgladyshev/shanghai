/**
 * Parse AMap `opentime` / `business.opentime` strings into weekly schedules.
 * Weekday uses PostgreSQL DOW: 0 = Sunday … 6 = Saturday.
 */

export type ScheduleSlot = {
  weekday: number;
  opensAt: string;
  closesAt: string;
};

const DEFAULT_OPENS = "09:00";
const DEFAULT_CLOSES = "21:00";

const DAY_ALIASES: Record<string, number> = {
  sun: 0,
  sunday: 0,
  "星期日": 0,
  "星期天": 0,
  "周日": 0,
  "周天": 0,
  "日": 0,
  mon: 1,
  monday: 1,
  "星期一": 1,
  "周一": 1,
  "一": 1,
  tue: 2,
  tuesday: 2,
  "星期二": 2,
  "周二": 2,
  "二": 2,
  wed: 3,
  wednesday: 3,
  "星期三": 3,
  "周三": 3,
  "三": 3,
  thu: 4,
  thursday: 4,
  "星期四": 4,
  "周四": 4,
  "四": 4,
  fri: 5,
  friday: 5,
  "星期五": 5,
  "周五": 5,
  "五": 5,
  sat: 6,
  saturday: 6,
  "星期六": 6,
  "周六": 6,
  "六": 6,
};

function normalizeTime(raw: string): string | null {
  const match = raw.trim().match(/^(\d{1,2}):(\d{2})(?::\d{2})?$/);
  if (!match) return null;
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (!Number.isInteger(hour) || !Number.isInteger(minute)) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return `${String(hour).padStart(2, "0")}:${String(minute).padStart(2, "0")}`;
}

function expandDayRange(start: number, end: number): number[] {
  const days: number[] = [];
  let cursor = start;
  for (let i = 0; i < 7; i += 1) {
    days.push(cursor);
    if (cursor === end) break;
    cursor = (cursor + 1) % 7;
  }
  return days;
}

function parseDayToken(token: string): number | null {
  const cleaned = token
    .trim()
    .toLowerCase()
    .replace(/\s+/g, "")
    .replace(/星期/g, "周");
  if (!cleaned) return null;
  const mapped = DAY_ALIASES[cleaned];
  return mapped ?? null;
}

function parseDays(segment: string): number[] {
  const text = segment
    .replace(/每天|每日|全周|一周七天|7\s*days?|everyday|daily/gi, "周一至周日")
    .replace(/工作日|weekdays?/gi, "周一至周五")
    .replace(/周末|weekends?/gi, "周六至周日");

  const rangeMatch = text.match(
    /(周[一二三四五六日天]|星期[一二三四五六日天]|mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)[^\d:]{0,4}(?:至|到|~|-|—|–)[^\d:]{0,4}(周[一二三四五六日天]|星期[一二三四五六日天]|mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)/i,
  );
  if (rangeMatch?.[1] && rangeMatch[2]) {
    const start = parseDayToken(rangeMatch[1]);
    const end = parseDayToken(rangeMatch[2]);
    if (start != null && end != null) return expandDayRange(start, end);
  }

  const single = text.match(
    /(周[一二三四五六日天]|星期[一二三四五六日天]|mon(?:day)?|tue(?:sday)?|wed(?:nesday)?|thu(?:rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)/i,
  );
  if (single?.[1]) {
    const day = parseDayToken(single[1]);
    if (day != null) return [day];
  }

  return [0, 1, 2, 3, 4, 5, 6];
}

function parseTimeRange(segment: string): { opensAt: string; closesAt: string } | null {
  if (/24\s*小时|二十四小时|全天|open\s*24/i.test(segment)) {
    return { opensAt: "00:00", closesAt: "23:59" };
  }
  const match = segment.match(
    /(\d{1,2}:\d{2}(?::\d{2})?)\s*[-~—–到至]\s*(\d{1,2}:\d{2}(?::\d{2})?)/,
  );
  if (!match?.[1] || !match[2]) return null;
  const opensAt = normalizeTime(match[1]);
  const closesAt = normalizeTime(match[2]);
  if (!opensAt || !closesAt) return null;
  return { opensAt, closesAt };
}

/** Split AMap strings that use `;` / `；` / newlines between day groups. */
function splitSegments(raw: string): string[] {
  return raw
    .split(/[;\n；]+/)
    .map((part) => part.trim())
    .filter(Boolean);
}

export function parseAmapOpeningHours(
  raw: string | null | undefined,
): ScheduleSlot[] {
  const text = typeof raw === "string" ? raw.trim() : "";
  if (!text) {
    return defaultWeeklyHours();
  }

  if (/休息|关门|closed|暂不营业/i.test(text) && !/\d{1,2}:\d{2}/.test(text)) {
    return [];
  }

  const slots: ScheduleSlot[] = [];
  const seen = new Set<string>();

  for (const segment of splitSegments(text)) {
    const times = parseTimeRange(segment);
    if (!times) continue;
    const days = parseDays(segment);
    for (const weekday of days) {
      const key = `${weekday}:${times.opensAt}`;
      if (seen.has(key)) continue;
      seen.add(key);
      slots.push({ weekday, opensAt: times.opensAt, closesAt: times.closesAt });
    }
  }

  if (slots.length === 0) {
    // Bare "09:00-21:00" without day labels → every day.
    const times = parseTimeRange(text);
    if (times) {
      return [0, 1, 2, 3, 4, 5, 6].map((weekday) => ({
        weekday,
        opensAt: times.opensAt,
        closesAt: times.closesAt,
      }));
    }
    return defaultWeeklyHours();
  }

  return slots.sort((a, b) => a.weekday - b.weekday || a.opensAt.localeCompare(b.opensAt));
}

export function defaultWeeklyHours(
  opensAt = DEFAULT_OPENS,
  closesAt = DEFAULT_CLOSES,
): ScheduleSlot[] {
  return [0, 1, 2, 3, 4, 5, 6].map((weekday) => ({
    weekday,
    opensAt,
    closesAt,
  }));
}

export function isOpenNow(
  schedules: ScheduleSlot[],
  now: Date,
  timeZone = "Asia/Shanghai",
): boolean {
  if (schedules.length === 0) return false;
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone,
    weekday: "short",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).formatToParts(now);
  const weekdayLabel = parts.find((p) => p.type === "weekday")?.value ?? "Sun";
  const hour = parts.find((p) => p.type === "hour")?.value ?? "00";
  const minute = parts.find((p) => p.type === "minute")?.value ?? "00";
  const weekdayMap: Record<string, number> = {
    Sun: 0,
    Mon: 1,
    Tue: 2,
    Wed: 3,
    Thu: 4,
    Fri: 5,
    Sat: 6,
  };
  const weekday = weekdayMap[weekdayLabel] ?? 0;
  const current = `${hour.padStart(2, "0")}:${minute.padStart(2, "0")}`;
  return schedules.some(
    (slot) =>
      slot.weekday === weekday &&
      current >= slot.opensAt &&
      current <= slot.closesAt,
  );
}
