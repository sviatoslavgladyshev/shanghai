"use client";

import { useEffect, useState } from "react";
import { ChevronDown, Loader2, LocateFixed, Search } from "lucide-react";
import { AmapSearchResultCard } from "./amap-search-result-card";
import type { MapSearchResult } from "./types";
import { Button, Input, Label, Skeleton } from "@/components/ui";
import {
  AMAP_CITY_LABELS,
  CHINA_CITY_IDS,
  type ChinaCityId,
  cityIdFromAmapLabel,
  cityIdFromCoords,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { apiFetch } from "@/lib/api";

const NEARBY_KEYWORDS = "附近"; // Used only for initial suggestions when the user hasn't typed yet.

export function AmapBusinessSearch({ onSelect }: { onSelect: (result: MapSearchResult) => void }) {
  const t = useT();
  const [query, setQuery] = useState("");
  // Default to Shanghai so Latin prefixes like "kirill" resolve via city-scoped AMap tips.
  const [cityId, setCityId] = useState<ChinaCityId | "">("shanghai");
  const [position, setPosition] = useState<{ latitude: number; longitude: number }>();
  const [results, setResults] = useState<MapSearchResult[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [selectingId, setSelectingId] = useState<string | null>(null);
  const [searchMode, setSearchMode] = useState<"query" | "nearby">("query");
  const [nearbyAttempted, setNearbyAttempted] = useState(false);

  const runSearch = async (
    keywords: string,
    mode: "query" | "nearby",
    options?: {
      posOverride?: { latitude: number; longitude: number };
      cityOverride?: ChinaCityId | "";
    },
  ) => {
    if (!keywords.trim()) return;
    setLoading(true);
    setError("");
    setSearchMode(mode);

    try {
      const pageSize = mode === "nearby" ? "5" : "10";
      const params = new URLSearchParams({ q: keywords.trim(), pageSize });
      const effectiveCity = options?.cityOverride ?? cityId;
      if (effectiveCity) params.set("city", AMAP_CITY_LABELS[effectiveCity]);
      const location = options?.posOverride ?? position;
      if (location) {
        params.set("latitude", String(location.latitude));
        params.set("longitude", String(location.longitude));
      }
      setResults(
        await apiFetch<MapSearchResult[]>(
          `/business/amap/search?${params.toString()}`,
        ),
      );
    } catch (e) {
      setError(e instanceof Error ? e.message : t("onboarding.import.error"));
    } finally {
      setLoading(false);
    }
  };

  const search = async (q = query) => {
    if (!q.trim()) return;
    await runSearch(q, "query");
  };

  const resolveCityFromLocation = (
    pos: { latitude: number; longitude: number },
    hits: MapSearchResult[],
  ): ChinaCityId | null => {
    for (const hit of hits) {
      const fromHit = hit.city ? cityIdFromAmapLabel(hit.city) : null;
      if (fromHit) return fromHit;
    }
    return cityIdFromCoords(pos.latitude, pos.longitude);
  };

  const runNearby = async (pos?: { latitude: number; longitude: number }) => {
    const p = pos ?? position;
    if (!p) return;
    setPosition(p);

    const resolvedCity = cityIdFromCoords(p.latitude, p.longitude);
    if (resolvedCity) setCityId(resolvedCity);

    setLoading(true);
    setError("");
    setSearchMode("nearby");
    try {
      const params = new URLSearchParams({
        q: NEARBY_KEYWORDS,
        pageSize: "5",
        latitude: String(p.latitude),
        longitude: String(p.longitude),
      });
      if (resolvedCity) params.set("city", AMAP_CITY_LABELS[resolvedCity]);
      const hits = await apiFetch<MapSearchResult[]>(
        `/business/amap/search?${params.toString()}`,
      );
      setResults(hits);
      const fromResults = resolveCityFromLocation(p, hits);
      if (fromResults) setCityId(fromResults);
    } catch (e) {
      setError(e instanceof Error ? e.message : t("onboarding.import.error"));
    } finally {
      setLoading(false);
    }
  };

  const select = async (result: MapSearchResult) => {
    if (selectingId) return;
    setSelectingId(result.id);
    try {
      await Promise.resolve(onSelect(result));
    } finally {
      setSelectingId(null);
    }
  };

  // On first load, show "top 5 nearby places" when geolocation is available.
  useEffect(() => {
    if (typeof window === "undefined") return;
    if (nearbyAttempted) return;
    if (!navigator.geolocation) return;

    setNearbyAttempted(true);
    navigator.geolocation.getCurrentPosition(
      (p) => {
        void runNearby({
          latitude: p.coords.latitude,
          longitude: p.coords.longitude,
        });
      },
      () => {
        // Ignore (permission denied / unsupported). User can still search manually.
      },
      { enableHighAccuracy: false, timeout: 7_500, maximumAge: 60_000 },
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (query.trim().length < 1) {
      if (searchMode === "query") setResults([]);
      return;
    }

    const timer = window.setTimeout(() => void search(), 350);
    return () => window.clearTimeout(timer);
  }, [query, cityId, position]);

  return (
    <div className="grid gap-4">
      <div>
        <h1 className="m-0 text-2xl font-semibold">{t("onboarding.import.findTitle")}</h1>
        <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.import.findBody")}</p>
      </div>
      <div className="grid gap-2">
        <Label htmlFor="map-search">{t("onboarding.import.searchPlaceholder")}</Label>
        <div className="flex gap-2">
          <Input
            id="map-search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder={t("onboarding.import.searchPlaceholder")}
          />
          <Button
            type="button"
            size="icon"
            aria-label={t("onboarding.import.searchButton")}
            onClick={() => void search()}
          >
            <Search className="h-4 w-4" />
          </Button>
        </div>
      </div>
      <div className="flex flex-col gap-2 sm:flex-row">
        <div className="relative">
          <select
            className="auth-input flex h-11 w-full sm:w-auto appearance-none rounded-lg border border-border bg-background px-3 pr-11 text-sm"
            value={cityId}
            onChange={(e) => setCityId(e.target.value as ChinaCityId | "")}
            aria-label={t("onboarding.import.cityLabel")}
          >
            <option value="">{t("onboarding.import.cityLabel")}</option>
            {CHINA_CITY_IDS.map((id) => (
              <option key={id} value={id}>
                {t(`onboarding.cities.${id}`)}
              </option>
            ))}
          </select>
          <ChevronDown
            className="pointer-events-none absolute right-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            strokeWidth={2}
            aria-hidden
          />
        </div>
        <Button
          type="button"
          variant="outline"
          className="w-full sm:w-auto"
          onClick={() => {
            setNearbyAttempted(true);
            navigator.geolocation?.getCurrentPosition((p) => {
              void runNearby({
                latitude: p.coords.latitude,
                longitude: p.coords.longitude,
              });
            });
          }}
        >
          <LocateFixed className="h-4 w-4" />
          {t("onboarding.import.useLocation")}
        </Button>
      </div>
      {loading ? (
        <div className="grid gap-3">
          {[1, 2, 3].map((n) => (
            <Skeleton key={n} className="h-28" />
          ))}
        </div>
      ) : null}
      {error ? (
        <div className="text-sm text-destructive">
          {error}{" "}
          <Button type="button" size="sm" variant="outline" onClick={() => void search()}>
            {t("onboarding.import.retry")}
          </Button>
        </div>
      ) : null}
      {!loading &&
      !error &&
      !results.length &&
      ((searchMode === "query" && query.trim().length >= 1) ||
        (searchMode === "nearby" && nearbyAttempted)) ? (
        <p className="text-sm text-muted-foreground">{t("onboarding.import.empty")}</p>
      ) : null}
      {!loading ? (
        <div className="grid gap-3">
          {results.map((result) => (
            <AmapSearchResultCard
              key={result.id}
              result={result}
              loading={selectingId === result.id}
              onSelect={() => void select(result)}
            />
          ))}
        </div>
      ) : null}
      {loading ? <Loader2 className="sr-only animate-spin" /> : null}
    </div>
  );
}
