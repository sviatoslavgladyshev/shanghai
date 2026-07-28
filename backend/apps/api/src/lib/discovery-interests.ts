/** Onboarding interest slugs ↔ directory business category labels. */

export const INTEREST_ALIAS_GROUPS: ReadonlyArray<readonly string[]> = [
  ["food", "еда", "ресторан", "рестораны", "餐厅", "美食"],
  ["cafe", "кафе", "кофе", "咖啡", "咖啡馆"],
  ["hotel", "отель", "отели", "酒店"],
  [
    "attraction",
    "достопримечательности",
    "достопримечательность",
    "景点",
    "аттракцион",
  ],
  ["health", "здоровье", "клиника", "клиники", "аптека", "аптеки", "医疗", "医院"],
  ["shopping", "магазин", "магазины", "шопинг", "购物"],
  ["transport", "транспорт", "метро", "交通"],
];

/** Expand raw tokens (slugs or labels) into a lowercase affinity set. */
export function expandInterestTokens(
  raw: Iterable<string> | null | undefined,
): Set<string> {
  const out = new Set<string>();
  if (!raw) return out;
  for (const token of raw) {
    const t = token.trim().toLowerCase();
    if (!t) continue;
    out.add(t);
    for (const group of INTEREST_ALIAS_GROUPS) {
      if (group.some((alias) => alias === t || t.includes(alias) || alias.includes(t))) {
        for (const alias of group) out.add(alias);
      }
    }
  }
  return out;
}

/** True when a business category matches any expanded preference token. */
export function categoryMatchesInterest(
  businessCategory: string | null | undefined,
  preferred: ReadonlySet<string> | readonly string[],
): boolean {
  const category = (businessCategory ?? "").trim().toLowerCase();
  if (!category) return false;
  const prefs =
    preferred instanceof Set
      ? preferred
      : expandInterestTokens(preferred);
  if (prefs.size === 0) return false;
  if (prefs.has(category)) return true;
  for (const token of prefs) {
    if (!token) continue;
    if (category.includes(token) || token.includes(category)) return true;
  }
  return false;
}
