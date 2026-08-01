import { config } from "../config.js";

export type AmapPlaceHit = {
  id: string;
  name: string;
  nameZh?: string;
  address: string;
  district?: string;
  city?: string;
  categoryName?: string;
  telephone?: string;
  latitude: number;
  longitude: number;
  distanceMeters?: number;
};

export type AmapPoiDetail = {
  amapPoiId: string;
  nameZh: string;
  nameEn: string | null;
  addressZh: string | null;
  province: string | null;
  city: string | null;
  district: string | null;
  township: string | null;
  street: string | null;
  streetNumber: string | null;
  longitude: number;
  latitude: number;
  telephone: string | null;
  categoryName: string | null;
  amapTypeCode: string | null;
  businessArea: string | null;
  postcode: string | null;
  openingHours: string | null;
  importRawVersion: string;
};

export type AmapSearchOptions = {
  city?: string;
  page?: number;
  pageSize?: number;
  latitude?: number;
  longitude?: number;
};

export type AmapNearbyOptions = {
  latitude: number;
  longitude: number;
  /** AMap POI type codes, comma-separated. Default: subway stations. */
  types?: string;
  radiusMeters?: number;
  limit?: number;
};

/** AMap type code for 地铁站 (subway / metro station). */
export const AMAP_METRO_STATION_TYPE = "150500";

export interface AmapProvider {
  placeDetails(amapPlaceId: string): Promise<AmapPoiDetail>;
  geocode(address: string, city?: string): Promise<unknown>;
  searchPlaces(query: string, options?: AmapSearchOptions): Promise<AmapPlaceHit[]>;
  searchNearby(options: AmapNearbyOptions): Promise<AmapPlaceHit[]>;
  nearestMetro(options: {
    latitude: number;
    longitude: number;
    radiusMeters?: number;
  }): Promise<AmapPlaceHit | null>;
}

type AmapPoiRaw = {
  id?: string;
  name?: string;
  address?: string | string[];
  adname?: string;
  cityname?: string;
  pname?: string;
  location?: string;
  type?: string;
  typecode?: string;
  tel?: string | string[];
  distance?: string | number;
  business_area?: string;
  postcode?: string;
  pcode?: string;
  citycode?: string;
  adcode?: string;
  street?: string | string[];
  streetNumber?: string | string[];
  number?: string | string[];
  township?: string;
  opentime?: string;
  business?: { opentime?: string; tel?: string | string[] };
};

type AmapSearchResponse = {
  status?: string;
  info?: string;
  infocode?: string;
  pois?: AmapPoiRaw[];
};

type AmapTipsResponse = {
  status?: string;
  info?: string;
  infocode?: string;
  tips?: AmapTipRaw[];
};

type AmapTipRaw = {
  id?: string | string[];
  name?: string;
  district?: string;
  address?: string | string[];
  location?: string | string[];
  typecode?: string;
  city?: string | string[];
};

type AmapDetailResponse = {
  status?: string;
  info?: string;
  infocode?: string;
  pois?: AmapPoiRaw[];
};

export const AMAP_IMPORT_RAW_VERSION = "place/detail@extensions=all;v1";

function toTrimmedText(value: unknown): string {
  if (typeof value === "string") return value.trim();
  if (typeof value === "number" || typeof value === "boolean") {
    return String(value).trim();
  }
  return "";
}

export function nullIfEmpty(value: unknown): string | null {
  const trimmed = toTrimmedText(value);
  return trimmed.length > 0 ? trimmed : null;
}

export function asText(value: unknown): string {
  if (Array.isArray(value)) {
    return value.map((part) => toTrimmedText(part)).filter(Boolean).join("").trim();
  }
  return toTrimmedText(value);
}

export function normalizeTelephone(
  value: unknown,
): string | null {
  if (Array.isArray(value)) {
    const joined = value.map((part) => toTrimmedText(part)).filter(Boolean).join(";");
    return nullIfEmpty(joined);
  }
  return nullIfEmpty(value);
}

export function parseLocation(
  raw?: string,
): { longitude: number; latitude: number } | null {
  if (!raw) return null;
  const parts = raw.split(",").map((part) => Number(part.trim()));
  const lng = parts[0];
  const lat = parts[1];
  if (lng === undefined || lat === undefined) return null;
  if (!Number.isFinite(lng) || !Number.isFinite(lat)) return null;
  if (Math.abs(lat) > 90 || Math.abs(lng) > 180) return null;
  return { longitude: lng, latitude: lat };
}

export function normalizePoiHit(poi: AmapPoiRaw): AmapPlaceHit | null {
  const coords = parseLocation(poi.location);
  if (!coords || !poi.name?.trim()) return null;
  // `place/detail` requires an actual AMap POI id. If the upstream payload
  // doesn't provide `id`, we can't reliably fetch details/import.
  const amapPoiId = poi.id == null ? null : String(poi.id).trim();
  if (!amapPoiId) return null;
  const address = asText(poi.address);
  const name = poi.name.trim();
  const distanceRaw =
    typeof poi.distance === "number"
      ? poi.distance
      : Number(String(poi.distance ?? "").trim());
  return {
    id: amapPoiId,
    name,
    nameZh: name,
    address:
      [poi.cityname, poi.adname, address].filter(Boolean).join(" ") ||
      address ||
      name,
    district: nullIfEmpty(poi.adname) ?? undefined,
    city: nullIfEmpty(poi.cityname) ?? undefined,
    categoryName: nullIfEmpty(poi.type) ?? undefined,
    telephone: normalizeTelephone(poi.tel) ?? undefined,
    latitude: coords.latitude,
    longitude: coords.longitude,
    distanceMeters: Number.isFinite(distanceRaw) ? distanceRaw : undefined,
  };
}

export function normalizePoiDetail(poi: AmapPoiRaw): AmapPoiDetail | null {
  const coords = parseLocation(poi.location);
  const nameZh = nullIfEmpty(poi.name);
  const amapPoiId = poi.id == null ? null : String(poi.id).trim();
  if (!coords || !nameZh || !amapPoiId) return null;
  const address = asText(poi.address);
  const tel =
    normalizeTelephone(poi.tel) ??
    normalizeTelephone(poi.business?.tel) ??
    null;
  const openingHours =
    nullIfEmpty(poi.opentime) ?? nullIfEmpty(poi.business?.opentime);
  return {
    amapPoiId,
    nameZh,
    nameEn: null,
    addressZh: nullIfEmpty(address),
    province: nullIfEmpty(poi.pname),
    city: nullIfEmpty(poi.cityname),
    district: nullIfEmpty(poi.adname),
    township: nullIfEmpty(poi.township),
    street: nullIfEmpty(asText(poi.street)),
    streetNumber: nullIfEmpty(asText(poi.streetNumber ?? poi.number)),
    longitude: coords.longitude,
    latitude: coords.latitude,
    telephone: tel,
    categoryName: nullIfEmpty(poi.type),
    amapTypeCode: nullIfEmpty(poi.typecode),
    businessArea: nullIfEmpty(poi.business_area),
    postcode: nullIfEmpty(poi.postcode),
    openingHours,
    importRawVersion: AMAP_IMPORT_RAW_VERSION,
  };
}

export class AmapProviderError extends Error {
  constructor(
    message: string,
    readonly code:
      | "AMAP_NOT_CONFIGURED"
      | "AMAP_RATE_LIMITED"
      | "AMAP_SEARCH_FAILED"
      | "AMAP_INVALID_RESPONSE"
      | "AMAP_POI_NOT_FOUND",
  ) {
    super(message);
    this.name = "AmapProviderError";
  }
}

export class HttpAmapProvider implements AmapProvider {
  private suspendedUntil = 0;
  private failures = 0;

  private async get(
    path: string,
    query: Record<string, string>,
  ): Promise<unknown> {
    if (!config.AMAP_SERVER_KEY) {
      throw new AmapProviderError(
        "AMAP_SERVER_KEY is not configured",
        "AMAP_NOT_CONFIGURED",
      );
    }
    if (Date.now() < this.suspendedUntil) {
      throw new AmapProviderError(
        "AMap provider temporarily suspended",
        "AMAP_RATE_LIMITED",
      );
    }
    const url = new URL(path, config.AMAP_BASE_URL);
    for (const [key, value] of Object.entries({
      ...query,
      key: config.AMAP_SERVER_KEY,
    })) {
      url.searchParams.set(key, value);
    }
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 4_000);
    try {
      const response = await fetch(url, { signal: controller.signal });
      if (response.status === 429) {
        throw new AmapProviderError("AMap rate limited", "AMAP_RATE_LIMITED");
      }
      if (!response.ok) throw new Error(`AMap HTTP ${response.status}`);
      const payload = (await response.json()) as {
        status?: string;
        info?: string;
        infocode?: string;
      };
      if (payload.status !== "1") {
        const info = payload.info?.trim() || "AMap rejected request";
        if (/CUQPS|DAILY_QUERY|USER_DAILY|LIMIT/i.test(info)) {
          throw new AmapProviderError(info, "AMAP_RATE_LIMITED");
        }
        throw new AmapProviderError(info, "AMAP_INVALID_RESPONSE");
      }
      this.failures = 0;
      return payload;
    } catch (error) {
      if (error instanceof AmapProviderError) {
        if (error.code === "AMAP_RATE_LIMITED") {
          this.suspendedUntil = Date.now() + 30_000;
        }
        throw error;
      }
      this.failures += 1;
      if (this.failures >= 5) this.suspendedUntil = Date.now() + 30_000;
      throw new AmapProviderError(
        error instanceof Error ? error.message : "AMap request failed",
        "AMAP_SEARCH_FAILED",
      );
    } finally {
      clearTimeout(timeout);
    }
  }

  async placeDetails(amapPlaceId: string): Promise<AmapPoiDetail> {
    const payload = (await this.get("/v3/place/detail", {
      id: amapPlaceId,
      extensions: "all",
    })) as AmapDetailResponse;
    const poi = payload.pois?.[0];
    const detail = poi ? normalizePoiDetail(poi) : null;
    if (!detail) {
      throw new AmapProviderError("POI not found", "AMAP_POI_NOT_FOUND");
    }
    return detail;
  }

  geocode(address: string, city?: string) {
    return this.get("/v3/geocode/geo", {
      address,
      ...(city ? { city } : {}),
    });
  }

  async searchPlaces(
    query: string,
    options: AmapSearchOptions = {},
  ): Promise<AmapPlaceHit[]> {
    const page = Math.max(1, options.page ?? 1);
    const pageSize = Math.min(25, Math.max(1, options.pageSize ?? 12));
    const hasLocation =
      Number.isFinite(options.latitude) && Number.isFinite(options.longitude);
    const location = hasLocation
      ? `${options.longitude},${options.latitude}`
      : undefined;

    const textQuery: Record<string, string> = {
      keywords: query,
      offset: String(pageSize),
      page: String(page),
      extensions: "all",
    };
    if (options.city) {
      textQuery.city = options.city;
      textQuery.citylimit = "true";
    }
    if (location) {
      textQuery.location = location;
      textQuery.sortrule = "distance";
    }

    const textPayload = (await this.get(
      "/v3/place/text",
      textQuery,
    )) as AmapSearchResponse;

    const textHits = collectHits(textPayload.pois);

    // place/text is weak on short Latin prefixes (e.g. "kirill" vs KIRILLITSA).
    // Input tips is AMap's autocomplete API and fills those gaps.
    let tipHits: AmapPlaceHit[] = [];
    try {
      const tipsQuery: Record<string, string> = {
        keywords: query,
        datatype: "poi",
      };
      // inputtips accepts `city` but not always `citylimit`.
      if (options.city) tipsQuery.city = options.city;
      if (location) tipsQuery.location = location;
      const tipsPayload = (await this.get(
        "/v3/assistant/inputtips",
        tipsQuery,
      )) as AmapTipsResponse;
      tipHits = collectTipHits(tipsPayload.tips);
    } catch {
      // Tips are best-effort — text results alone still work.
    }

    return mergeHits(textHits, tipHits, pageSize);
  }

  async searchNearby(options: AmapNearbyOptions): Promise<AmapPlaceHit[]> {
    const latitude = options.latitude;
    const longitude = options.longitude;
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return [];
    }
    const radius = Math.min(
      5000,
      Math.max(100, Math.floor(options.radiusMeters ?? 1500)),
    );
    const limit = Math.min(25, Math.max(1, options.limit ?? 5));
    const payload = (await this.get("/v3/place/around", {
      location: `${longitude},${latitude}`,
      types: options.types?.trim() || AMAP_METRO_STATION_TYPE,
      radius: String(radius),
      sortrule: "distance",
      offset: String(limit),
      page: "1",
      extensions: "base",
    })) as AmapSearchResponse;

    return collectHits(payload.pois);
  }

  async nearestMetro(options: {
    latitude: number;
    longitude: number;
    radiusMeters?: number;
  }): Promise<AmapPlaceHit | null> {
    const hits = await this.searchNearby({
      latitude: options.latitude,
      longitude: options.longitude,
      types: AMAP_METRO_STATION_TYPE,
      radiusMeters: options.radiusMeters ?? 2000,
      limit: 1,
    });
    return hits[0] ?? null;
  }
}

function collectHits(pois: AmapPoiRaw[] | undefined): AmapPlaceHit[] {
  const hits: AmapPlaceHit[] = [];
  for (const poi of pois ?? []) {
    const hit = normalizePoiHit(poi);
    if (hit) hits.push(hit);
  }
  return hits;
}

function tipField(value: string | string[] | undefined): string {
  if (Array.isArray(value)) return "";
  return typeof value === "string" ? value.trim() : "";
}

/** Map AMap input-tips rows that already resolve to a concrete POI. */
export function normalizeTipHit(tip: AmapTipRaw): AmapPlaceHit | null {
  const id = tipField(tip.id);
  if (!id) return null;
  const coords = parseLocation(tipField(tip.location));
  if (!coords) return null;
  const name = tipField(tip.name);
  if (!name) return null;
  const address = tipField(tip.address);
  const district = tipField(tip.district);
  return {
    id,
    name,
    nameZh: name,
    address: address || district || name,
    district: district || undefined,
    city: tipField(tip.city) || undefined,
    categoryName: undefined,
    latitude: coords.latitude,
    longitude: coords.longitude,
  };
}

function collectTipHits(tips: AmapTipRaw[] | undefined): AmapPlaceHit[] {
  const hits: AmapPlaceHit[] = [];
  for (const tip of tips ?? []) {
    const hit = normalizeTipHit(tip);
    if (hit) hits.push(hit);
  }
  return hits;
}

function mergeHits(
  primary: AmapPlaceHit[],
  secondary: AmapPlaceHit[],
  limit: number,
): AmapPlaceHit[] {
  const seen = new Set<string>();
  const out: AmapPlaceHit[] = [];
  for (const hit of [...primary, ...secondary]) {
    if (seen.has(hit.id)) continue;
    seen.add(hit.id);
    out.push(hit);
    if (out.length >= limit) break;
  }
  return out;
}

export const amapProvider = new HttpAmapProvider();
