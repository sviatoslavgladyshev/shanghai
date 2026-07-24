import { config } from "../config.js";

export interface AmapProvider {
  placeDetails(amapPlaceId: string): Promise<unknown>;
  geocode(address: string, city?: string): Promise<unknown>;
}

export class HttpAmapProvider implements AmapProvider {
  private suspendedUntil = 0;
  private failures = 0;

  private async get(path: string, query: Record<string, string>): Promise<unknown> {
    if (!config.AMAP_SERVER_KEY) throw new Error("AMAP_SERVER_KEY is not configured");
    if (Date.now() < this.suspendedUntil) throw new Error("AMap provider temporarily suspended");
    const url = new URL(path, config.AMAP_BASE_URL);
    for (const [key, value] of Object.entries({ ...query, key: config.AMAP_SERVER_KEY })) {
      url.searchParams.set(key, value);
    }
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 4_000);
    try {
      const response = await fetch(url, { signal: controller.signal });
      if (!response.ok) throw new Error(`AMap HTTP ${response.status}`);
      const payload = await response.json() as { status?: string };
      if (payload.status !== "1") throw new Error("AMap rejected request");
      this.failures = 0;
      return payload;
    } catch (error) {
      this.failures += 1;
      if (this.failures >= 5) this.suspendedUntil = Date.now() + 30_000;
      throw error;
    } finally {
      clearTimeout(timeout);
    }
  }

  placeDetails(amapPlaceId: string) {
    return this.get("/v3/place/detail", { id: amapPlaceId, extensions: "all" });
  }
  geocode(address: string, city?: string) {
    return this.get("/v3/geocode/geo", { address, ...(city ? { city } : {}) });
  }
}
