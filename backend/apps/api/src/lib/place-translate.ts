import { config } from "../config.js";
import { formatMetroStationName } from "./business-metro.js";

const CJK_RE = /[\u4e00-\u9fff]/;
/** AMap often appends walking directions in parentheses, e.g. (南京东路地铁站3号口步行290米). */
const METRO_PAREN_RE = /[（(]([^）)]*?地铁站[^）)]*)[）)]/u;

export function hasCjk(value: string): boolean {
  return CJK_RE.test(value);
}

/**
 * Pull the nearest-metro parenthetical out of a Chinese address so the address
 * field stays a street address and metro lives in its own field.
 */
export function splitMetroFromChineseAddress(addressZh: string): {
  addressZh: string;
  metroZh: string | null;
} {
  const trimmed = addressZh.trim();
  if (!trimmed) return { addressZh: "", metroZh: null };
  const match = trimmed.match(METRO_PAREN_RE);
  if (!match?.[1]) return { addressZh: trimmed, metroZh: null };
  const metroZh = formatMetroStationName(match[1]) || null;
  const cleaned = trimmed
    .replace(match[0], "")
    .replace(/\s{2,}/g, " ")
    .replace(/,\s*,/g, ",")
    .replace(/^[,\s]+|[,\s]+$/g, "")
    .trim();
  return { addressZh: cleaned || trimmed, metroZh };
}

/** Very small offline fallback for common Shanghai street bits. */
const STREET_FALLBACK: Array<[RegExp, string]> = [
  [/上海市?/g, "Shanghai "],
  [/北京市?/g, "Beijing "],
  [/黄浦区/g, "Huangpu District "],
  [/静安区/g, "Jing'an District "],
  [/浦东新区/g, "Pudong New Area "],
  [/徐汇区/g, "Xuhui District "],
  [/长宁区/g, "Changning District "],
  [/南京东路/g, "East Nanjing Road "],
  [/南京西路/g, "West Nanjing Road "],
  [/淮海中路/g, "Middle Huaihai Road "],
  [/汉口路/g, "Hankou Road "],
  [/中山东一路/g, "Zhongshan East 1st Road "],
  [/地铁站/g, " Metro Station "],
  [/号口/g, " Exit "],
  [/步行/g, " walk "],
  [/米/g, "m "],
  [/号/g, " "],
  [/层/g, "F "],
  [/路/g, " Road "],
  [/街/g, " Street "],
  [/弄/g, " Lane "],
  [/大道/g, " Avenue "],
];

function offlineTranslateAddress(chinese: string): string {
  let out = chinese;
  for (const [pattern, replacement] of STREET_FALLBACK) {
    out = out.replace(pattern, replacement);
  }
  // Drop leftover CJK so we never ship Chinese in the "translation" field.
  out = out.replace(/[\u4e00-\u9fff]+/g, " ").replace(/\s+/g, " ").trim();
  return out;
}

/**
 * Translate a Chinese address / metro label to English.
 * Prefers OpenAI when configured; otherwise uses a small offline map.
 */
export async function translateChinesePlaceText(
  chinese: string,
  kind: "address" | "metro" = "address",
): Promise<string | null> {
  const trimmed = chinese.trim();
  if (!trimmed) return null;
  if (!hasCjk(trimmed)) return trimmed;

  if (config.OPENAI_API_KEY) {
    try {
      const response = await fetch(
        `${config.OPENAI_BASE_URL.replace(/\/$/, "")}/chat/completions`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            authorization: `Bearer ${config.OPENAI_API_KEY}`,
          },
          body: JSON.stringify({
            model: config.OPENAI_VISION_MODEL,
            temperature: 0,
            messages: [
              {
                role: "system",
                content:
                  kind === "metro"
                    ? "Translate Chinese metro/subway station names to a short English station name only (no walking directions, no exit numbers). Reply with ONLY the English name, no quotes."
                    : "Translate Chinese street addresses in mainland China to clear English for travelers. Keep building numbers and floor. Do NOT include metro/subway walking directions. Reply with ONLY the English address, no quotes.",
              },
              { role: "user", content: trimmed },
            ],
          }),
        },
      );
      if (response.ok) {
        const payload = (await response.json()) as {
          choices?: Array<{ message?: { content?: string } }>;
        };
        const text = payload.choices?.[0]?.message?.content?.trim() ?? "";
        if (text && !hasCjk(text)) return text.replace(/^["']|["']$/g, "");
      }
    } catch {
      // fall through
    }
  }

  const offline = offlineTranslateAddress(trimmed);
  return offline.length > 0 ? offline : null;
}
