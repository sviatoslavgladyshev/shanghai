/** Shared China business options for onboarding / settings. */

export const BUSINESS_CATEGORY_IDS = [
  "restaurant",
  "cafe",
  "clinic",
  "spa",
  "hotel",
  "shopping",
  "bar",
  "beauty",
  "fitness",
  "other",
] as const;

export type BusinessCategoryId = (typeof BUSINESS_CATEGORY_IDS)[number];

/** Values stored on the business record (directory-facing Russian labels). */
export const BUSINESS_CATEGORY_VALUES: Record<BusinessCategoryId, string> = {
  restaurant: "Ресторан",
  cafe: "Кафе",
  clinic: "Клиники",
  spa: "Спа",
  hotel: "Отели",
  shopping: "Магазины",
  bar: "Бар",
  beauty: "Салон красоты",
  fitness: "Фитнес",
  other: "Другое",
};

export const CHINA_CITY_IDS = [
  "shanghai",
  "beijing",
  "shenzhen",
  "guangzhou",
  "chengdu",
  "hangzhou",
  "nanjing",
  "suzhou",
  "wuhan",
  "chongqing",
  "xian",
  "tianjin",
  "qingdao",
  "dalian",
  "xiamen",
  "ningbo",
  "changsha",
  "zhengzhou",
  "kunming",
  "sanya",
] as const;

export type ChinaCityId = (typeof CHINA_CITY_IDS)[number];

/** Values stored on the business record (directory-facing Russian names). */
export const CHINA_CITY_VALUES: Record<ChinaCityId, string> = {
  shanghai: "Шанхай",
  beijing: "Пекин",
  shenzhen: "Шэньчжэнь",
  guangzhou: "Гуанчжоу",
  chengdu: "Чэнду",
  hangzhou: "Ханчжоу",
  nanjing: "Нанкин",
  suzhou: "Сучжоу",
  wuhan: "Ухань",
  chongqing: "Чунцин",
  xian: "Сиань",
  tianjin: "Тяньцзинь",
  qingdao: "Циндао",
  dalian: "Далянь",
  xiamen: "Сямэнь",
  ningbo: "Нинбо",
  changsha: "Чанша",
  zhengzhou: "Чжэнчжоу",
  kunming: "Куньмин",
  sanya: "Санья",
};

export const DEFAULT_COUNTRY_REGION = "China";

export function categoryIdFromValue(value: string): BusinessCategoryId | null {
  const trimmed = value.trim();
  for (const id of BUSINESS_CATEGORY_IDS) {
    if (BUSINESS_CATEGORY_VALUES[id] === trimmed || id === trimmed) return id;
  }
  return null;
}

export function cityIdFromValue(value: string): ChinaCityId | null {
  const trimmed = value.trim();
  for (const id of CHINA_CITY_IDS) {
    if (CHINA_CITY_VALUES[id] === trimmed || id === trimmed) return id;
  }
  return null;
}
