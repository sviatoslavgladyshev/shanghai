/**
 * Expand a free-text place query into AMap-friendly variants.
 * Cyrillic names (e.g. «кириллица», «борщ и компот») rarely hit Latin/Chinese
 * AMap listings unless we also search a Latin transliteration and a few
 * typo-tolerant forms.
 * English street addresses (e.g. "Nanjing West Road") need Chinese forms
 * like 「南京西路」 because AMap indexes streets primarily in Chinese.
 */

const CYRILLIC_RE = /[\u0400-\u04FF]/;
const LATIN_RE = /[A-Za-z]/;
const CJK_RE = /[\u4e00-\u9fff]/;

const CYRILLIC_TO_LATIN: Record<string, string> = {
  а: "a",
  б: "b",
  в: "v",
  г: "g",
  д: "d",
  е: "e",
  ё: "e",
  ж: "zh",
  з: "z",
  и: "i",
  й: "i",
  к: "k",
  л: "l",
  м: "m",
  н: "n",
  о: "o",
  п: "p",
  р: "r",
  с: "s",
  т: "t",
  у: "u",
  ф: "f",
  х: "kh",
  ц: "ts",
  ч: "ch",
  ш: "sh",
  щ: "shch",
  ъ: "",
  ы: "y",
  ь: "",
  э: "e",
  ю: "yu",
  я: "ya",
};

/** Softer / alternate spellings that people and menus often use. */
const CYRILLIC_TO_LATIN_ALT: Record<string, string> = {
  ...CYRILLIC_TO_LATIN,
  ё: "yo",
  ж: "j",
  х: "h",
  щ: "sch",
  ю: "ju",
  я: "ja",
  ц: "c",
};

/** Common China street stems (pinyin / English) → Chinese. */
const STREET_NAME_MAP: Array<[RegExp, string]> = [
  [/\beast\s+nanjing\b/gi, "南京东"],
  [/\bwest\s+nanjing\b/gi, "南京西"],
  [/\bnanjing\b/gi, "南京"],
  [/\bhuaihai\b/gi, "淮海"],
  [/\byanan\b/gi, "延安"],
  [/\byan'?an\b/gi, "延安"],
  [/\bzhongshan\b/gi, "中山"],
  [/\bsichuan\b/gi, "四川"],
  [/\bhenan\b/gi, "河南"],
  [/\bfuzhou\b/gi, "福州"],
  [/\bbeijing\b/gi, "北京"],
  [/\bxizang\b/gi, "西藏"],
  [/\btibet\b/gi, "西藏"],
  [/\bwujiaochang\b/gi, "五角场"],
  [/\blujiazui\b/gi, "陆家嘴"],
  [/\bxintiandi\b/gi, "新天地"],
  [/\bfangbang\b/gi, "方浜"],
  [/\bwaitan\b/gi, "外滩"],
  [/\bthe\s+bund\b/gi, "外滩"],
  [/\bpeople'?s\s+square\b/gi, "人民广场"],
  [/\bhengshan\b/gi, "衡山"],
  [/\bwukang\b/gi, "武康"],
  [/\banfu\b/gi, "安福"],
  [/\bjulu\b/gi, "巨鹿"],
  [/\bchangning\b/gi, "长宁"],
  [/\bjingan\b/gi, "静安"],
  [/\bjing'?an\b/gi, "静安"],
  [/\bhuangpu\b/gi, "黄浦"],
  [/\bpudong\b/gi, "浦东"],
  [/\bxuhui\b/gi, "徐汇"],
  [/\bhongqiao\b/gi, "虹桥"],
];

const STREET_WORD_MAP: Array<[RegExp, string]> = [
  [/\b(middle|mid)\b/gi, "中"],
  [/\b(east)\b/gi, "东"],
  [/\b(west)\b/gi, "西"],
  [/\b(north)\b/gi, "北"],
  [/\b(south)\b/gi, "南"],
  [/\b(avenues?|aves?|blvd|boulevard)\b/gi, "大道"],
  [/\b(roads?|rds?)\b/gi, "路"],
  [/\b(streets?|sts?)\b/gi, "街"],
  [/\b(lanes?)\b/gi, "弄"],
  [/\b(alleys?)\b/gi, "巷"],
  [/\b(no\.?|number|#)\s*/gi, "号"],
];

function normalizeSpaces(value: string): string {
  return value.trim().replace(/\s+/g, " ");
}

export function hasCyrillic(value: string): boolean {
  return CYRILLIC_RE.test(value);
}

export function hasLatin(value: string): boolean {
  return LATIN_RE.test(value);
}

export function hasCjk(value: string): boolean {
  return CJK_RE.test(value);
}

/** Latin-script address / street text without Chinese characters. */
export function looksLikeLatinAddress(value: string): boolean {
  const trimmed = normalizeSpaces(value);
  if (!trimmed || !hasLatin(trimmed) || hasCjk(trimmed) || hasCyrillic(trimmed)) {
    return false;
  }
  return (
    /\b(road|rd|street|st|ave|avenue|blvd|lane|alley|middle|east|west|north|south)\b/i.test(
      trimmed,
    ) ||
    /\d/.test(trimmed) ||
    trimmed.split(" ").length >= 2
  );
}

/**
 * Turn English/pinyin street phrases into Chinese variants AMap can resolve.
 * Example: "Nanjing West Road" → "南京西路"
 */
export function englishAddressToChineseVariants(raw: string): string[] {
  if (!looksLikeLatinAddress(raw) && !(hasLatin(raw) && !hasCjk(raw))) {
    return [];
  }

  let working = normalizeSpaces(raw);
  // Drop city suffixes when the search is already city-scoped.
  working = working
    .replace(/\b(shanghai|beijing|shenzhen|guangzhou|china)\b/gi, " ")
    .replace(/,/g, " ");
  working = normalizeSpaces(working);
  if (!working) return [];

  for (const [pattern, replacement] of STREET_NAME_MAP) {
    working = working.replace(pattern, replacement);
  }
  for (const [pattern, replacement] of STREET_WORD_MAP) {
    working = working.replace(pattern, replacement);
  }

  // Remove leftover filler English words; keep digits and CJK.
  working = working
    .replace(/\b(the|of|and|near|at)\b/gi, " ")
    .replace(/[^\u4e00-\u9fff0-9号弄巷路街大道东西南北中]/g, " ");
  working = normalizeSpaces(working).replace(/\s+/g, "");

  const out: string[] = [];
  if (working.length >= 2 && hasCjk(working)) out.push(working);
  return out;
}

export function cyrillicToLatin(
  value: string,
  map: Record<string, string> = CYRILLIC_TO_LATIN,
): string {
  let out = "";
  for (const char of value) {
    const lower = char.toLowerCase();
    const mapped = map[lower];
    if (mapped === undefined) {
      out += char;
      continue;
    }
    if (!mapped) continue;
    out +=
      char === lower
        ? mapped
        : mapped.charAt(0).toUpperCase() + mapped.slice(1);
  }
  return normalizeSpaces(out);
}

/** Collapse repeated letters: kirillitsa → kirilitsa (common typo / soft match). */
export function collapseRepeatedLetters(value: string): string {
  return value.replace(/([a-zA-Zа-яА-ЯёЁ])\1+/g, "$1");
}

/**
 * Adjacent-letter swaps for short Latin tokens (typo tolerance).
 * Caps the number of variants to avoid request explosions.
 */
export function adjacentTypos(value: string, limit = 4): string[] {
  const letters = [...value];
  if (letters.length < 4 || letters.length > 18) return [];
  if (!/^[a-zA-Z\s'-]+$/.test(value)) return [];
  const out: string[] = [];
  for (let i = 0; i < letters.length - 1 && out.length < limit; i += 1) {
    if (letters[i] === " " || letters[i + 1] === " ") continue;
    if (letters[i] === letters[i + 1]) continue;
    const swapped = [...letters];
    const a = swapped[i]!;
    swapped[i] = swapped[i + 1]!;
    swapped[i + 1] = a;
    out.push(swapped.join(""));
  }
  return out;
}

export function expandAmapSearchQueries(raw: string): string[] {
  const query = normalizeSpaces(raw);
  if (!query) return [];

  const variants: string[] = [];
  const add = (candidate: string | null | undefined) => {
    const next = normalizeSpaces(candidate ?? "");
    if (!next) return;
    if (variants.some((v) => v.toLowerCase() === next.toLowerCase())) return;
    variants.push(next);
  };

  add(query);

  if (hasCyrillic(query)) {
    const latin = cyrillicToLatin(query);
    const latinAlt = cyrillicToLatin(query, CYRILLIC_TO_LATIN_ALT);
    add(latin);
    add(latinAlt);
    add(collapseRepeatedLetters(latin));
    add(collapseRepeatedLetters(latinAlt));
  } else if (looksLikeLatinAddress(query)) {
    // Prefer Chinese street forms over adjacent typos for English addresses.
    for (const chinese of englishAddressToChineseVariants(query)) add(chinese);
  } else {
    add(collapseRepeatedLetters(query));
    for (const typo of adjacentTypos(query, 3)) add(typo);
    for (const chinese of englishAddressToChineseVariants(query)) add(chinese);
  }

  // Multi-word: also search distinctive tokens (борщ, компот, кириллица…).
  // Skip for English street addresses — "Road"/"West" tokens are noise.
  if (!looksLikeLatinAddress(query)) {
    const tokens = query.split(" ").filter((part) => part.length >= 4);
    if (tokens.length > 1) {
      for (const token of tokens.slice(0, 3)) {
        add(token);
        if (hasCyrillic(token)) {
          const latinToken = cyrillicToLatin(token);
          add(latinToken);
          add(collapseRepeatedLetters(latinToken));
        } else {
          add(collapseRepeatedLetters(token));
        }
      }
    }
  }

  // Keep the fan-out small — each variant hits place/text + inputtips.
  return variants.slice(0, 8);
}
