/** Tiny client-side English fallback for China street addresses (settings UX). */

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
  [/汉口路/g, "Hankou Road "],
  [/地铁站/g, " Metro Station "],
  [/号口/g, " Exit "],
  [/步行/g, " walk "],
  [/米/g, "m "],
  [/号/g, " "],
  [/层/g, "F "],
  [/路/g, " Road "],
  [/街/g, " Street "],
  [/区/g, " District "],
];

export function hasCjkClient(value: string): boolean {
  return /[\u4e00-\u9fff]/.test(value);
}

export function offlineTranslateAddressClient(chinese: string): string {
  let out = chinese.trim();
  if (!out) return "";
  // Drop metro walking parentheses — metro has its own field.
  out = out.replace(/[（(][^）)]*?地铁站[^）)]*[）)]/gu, "");
  for (const [pattern, replacement] of STREET_FALLBACK) {
    out = out.replace(pattern, replacement);
  }
  return out.replace(/[\u4e00-\u9fff]+/g, " ").replace(/\s+/g, " ").replace(/,\s*,/g, ",").trim();
}

/** Keep station name only — drop walking directions / exit numbers. */
export function sanitizeMetroClient(raw: string): string {
  let out = raw.trim();
  if (!out) return "";
  out = out
    .replace(/\s*\d*\s*Exit\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/\s*号口\s*步行\s*\d+\s*米/gu, "")
    .replace(/\s{2,}/g, " ")
    .trim();
  const station = out.match(/^(.+?(?:Metro Station|Station))/i);
  if (station) return station[1].trim();
  return out;
}

export function offlineTranslateMetroClient(chinese: string): string {
  let out = chinese.trim();
  if (!out) return "";
  // Prefer content inside metro parentheses if present.
  const paren = out.match(/[（(]([^）)]*?地铁站[^）)]*)[）)]/u);
  if (paren?.[1]) out = paren[1];
  out = out
    .replace(/\s*\d*\s*Exit\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/\s*walk\s*\d+\s*m\.?/gi, "")
    .replace(/号口/gu, " ")
    .replace(/步行\s*\d+\s*米/gu, " ")
    .replace(/地铁站$/u, " Metro Station")
    .trim();
  for (const [pattern, replacement] of STREET_FALLBACK) {
    out = out.replace(pattern, replacement);
  }
  return sanitizeMetroClient(
    out.replace(/[\u4e00-\u9fff]+/g, " ").replace(/\s+/g, " ").trim(),
  );
}
