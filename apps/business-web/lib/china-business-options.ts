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

/** AMap `city` query labels (Chinese short names). */
export const AMAP_CITY_LABELS: Record<ChinaCityId, string> = {
  shanghai: "上海",
  beijing: "北京",
  shenzhen: "深圳",
  guangzhou: "广州",
  chengdu: "成都",
  hangzhou: "杭州",
  nanjing: "南京",
  suzhou: "苏州",
  wuhan: "武汉",
  chongqing: "重庆",
  xian: "西安",
  tianjin: "天津",
  qingdao: "青岛",
  dalian: "大连",
  xiamen: "厦门",
  ningbo: "宁波",
  changsha: "长沙",
  zhengzhou: "郑州",
  kunming: "昆明",
  sanya: "三亚",
};

const CHINA_CITY_CENTERS: Record<ChinaCityId, { lat: number; lng: number }> = {
  shanghai: { lat: 31.2304, lng: 121.4737 },
  beijing: { lat: 39.9042, lng: 116.4074 },
  shenzhen: { lat: 22.5431, lng: 114.0579 },
  guangzhou: { lat: 23.1291, lng: 113.2644 },
  chengdu: { lat: 30.5728, lng: 104.0668 },
  hangzhou: { lat: 30.2741, lng: 120.1551 },
  nanjing: { lat: 32.0603, lng: 118.7969 },
  suzhou: { lat: 31.2989, lng: 120.5853 },
  wuhan: { lat: 30.5928, lng: 114.3055 },
  chongqing: { lat: 29.563, lng: 106.5516 },
  xian: { lat: 34.3416, lng: 108.9398 },
  tianjin: { lat: 39.3434, lng: 117.3616 },
  qingdao: { lat: 36.0671, lng: 120.3826 },
  dalian: { lat: 38.914, lng: 121.6147 },
  xiamen: { lat: 24.4798, lng: 118.0894 },
  ningbo: { lat: 29.8683, lng: 121.544 },
  changsha: { lat: 28.2282, lng: 112.9388 },
  zhengzhou: { lat: 34.7466, lng: 113.6254 },
  kunming: { lat: 25.0389, lng: 102.7183 },
  sanya: { lat: 18.2528, lng: 109.5119 },
};

function haversineKm(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

/** Map AMap city/district labels like `上海市` / `上海` to our city id. */
export function cityIdFromAmapLabel(value: string): ChinaCityId | null {
  const trimmed = value.trim();
  if (!trimmed) return null;
  const fromStored = cityIdFromValue(trimmed);
  if (fromStored) return fromStored;
  const short = trimmed.replace(/市$/, "");
  for (const id of CHINA_CITY_IDS) {
    const label = AMAP_CITY_LABELS[id];
    if (label === trimmed || label === short || `${label}市` === trimmed) {
      return id;
    }
  }
  return null;
}

/** Nearest supported city for a GPS fix (within ~120 km of a city center). */
export function cityIdFromCoords(
  latitude: number,
  longitude: number,
): ChinaCityId | null {
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return null;
  let bestId: ChinaCityId | null = null;
  let bestKm = Infinity;
  for (const id of CHINA_CITY_IDS) {
    const center = CHINA_CITY_CENTERS[id];
    const km = haversineKm(latitude, longitude, center.lat, center.lng);
    if (km < bestKm) {
      bestKm = km;
      bestId = id;
    }
  }
  return bestKm <= 120 ? bestId : null;
}
