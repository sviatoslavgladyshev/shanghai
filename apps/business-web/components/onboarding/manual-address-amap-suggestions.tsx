"use client";

import { useEffect, useState } from "react";
import { Check, LocateFixed, MapPin, MapPinOff, Search } from "lucide-react";
import { Button, Input } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import {
  AMAP_CITY_LABELS,
  cityIdFromAmapLabel,
  cityIdFromCoords,
  cityIdFromValue,
  type ChinaCityId,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import type { MapSearchResult } from "@/components/onboarding/amap-import/types";

const NEARBY_KEYWORDS = "附近";

function formatAddress(result: MapSearchResult): string {
  const parts = [result.address, result.district, result.city].filter(Boolean);
  const joined = parts.length > 0 ? parts.join(", ") : "";
  const name = result.name?.trim() || "";
  // Keep English/Latin street text visible when AMap only returned Chinese.
  if (
    name &&
    /[A-Za-z]/.test(name) &&
    joined &&
    !/[A-Za-z]/.test(joined) &&
    name !== joined
  ) {
    return `${name} · ${joined}`;
  }
  return joined || name;
}

function hasLatin(value: string): boolean {
  return /[A-Za-z]/.test(value);
}

export function ManualAddressAmapField({
  value,
  city,
  disabled,
  onAddressChange,
  onCityChange,
}: {
  value: string;
  city?: string;
  disabled?: boolean;
  onAddressChange: (address: string) => void;
  onCityChange?: (cityId: ChinaCityId) => void;
}) {
  const t = useT();
  const [results, setResults] = useState<MapSearchResult[]>([]);
  const [loading, setLoading] = useState(false);
  const [locating, setLocating] = useState(false);
  const [error, setError] = useState("");
  const [position, setPosition] = useState<{
    latitude: number;
    longitude: number;
  }>();
  const [searchMode, setSearchMode] = useState<"query" | "nearby">("query");
  const [nearbyAttempted, setNearbyAttempted] = useState(false);
  const [addressOnly, setAddressOnly] = useState(false);
  const [selectedPlace, setSelectedPlace] = useState<MapSearchResult | null>(
    null,
  );

  const cityId = city ? cityIdFromValue(city) : null;
  const trimmedValue = value.trim();
  const canUseTypedOnly = trimmedValue.length >= 2;
  const isLocked = addressOnly || selectedPlace != null;

  function clearSelection() {
    setAddressOnly(false);
    setSelectedPlace(null);
  }

  async function runSearch(
    keywords: string,
    mode: "query" | "nearby",
    options?: {
      posOverride?: { latitude: number; longitude: number };
      cityOverride?: ChinaCityId | null;
    },
  ) {
    const trimmed = keywords.trim();
    if (!trimmed) return;

    setLoading(true);
    setError("");
    setSearchMode(mode);
    clearSelection();

    try {
      const params = new URLSearchParams({
        q: trimmed,
        pageSize: mode === "nearby" ? "5" : "8",
      });
      const effectiveCity = options?.cityOverride ?? cityId;
      if (effectiveCity) {
        params.set("city", AMAP_CITY_LABELS[effectiveCity]);
      }
      const location = options?.posOverride ?? position;
      if (location) {
        params.set("latitude", String(location.latitude));
        params.set("longitude", String(location.longitude));
      }
      const hits = await apiFetch<MapSearchResult[]>(
        `/business/amap/search?${params.toString()}`,
      );
      setResults(Array.isArray(hits) ? hits : []);
    } catch (e) {
      setResults([]);
      setError(e instanceof Error ? e.message : t("onboarding.import.error"));
    } finally {
      setLoading(false);
    }
  }

  function resolveCityFromHits(
    pos: { latitude: number; longitude: number },
    hits: MapSearchResult[],
  ): ChinaCityId | null {
    for (const hit of hits) {
      const fromHit = hit.city ? cityIdFromAmapLabel(hit.city) : null;
      if (fromHit) return fromHit;
    }
    return cityIdFromCoords(pos.latitude, pos.longitude);
  }

  async function runNearby(pos: { latitude: number; longitude: number }) {
    setPosition(pos);
    setNearbyAttempted(true);
    setLocating(false);
    clearSelection();

    const resolvedCity = cityIdFromCoords(pos.latitude, pos.longitude);
    if (resolvedCity) onCityChange?.(resolvedCity);

    setLoading(true);
    setError("");
    setSearchMode("nearby");
    try {
      const params = new URLSearchParams({
        q: NEARBY_KEYWORDS,
        pageSize: "5",
        latitude: String(pos.latitude),
        longitude: String(pos.longitude),
      });
      if (resolvedCity) params.set("city", AMAP_CITY_LABELS[resolvedCity]);
      const hits = await apiFetch<MapSearchResult[]>(
        `/business/amap/search?${params.toString()}`,
      );
      const list = Array.isArray(hits) ? hits : [];
      setResults(list);
      const fromResults = resolveCityFromHits(pos, list);
      if (fromResults) onCityChange?.(fromResults);
    } catch (e) {
      setResults([]);
      setError(e instanceof Error ? e.message : t("onboarding.import.error"));
    } finally {
      setLoading(false);
    }
  }

  function locate() {
    if (!navigator.geolocation) {
      setError(t("onboarding.addressLocationUnsupported"));
      return;
    }
    setLocating(true);
    setError("");
    navigator.geolocation.getCurrentPosition(
      (p) => {
        void runNearby({
          latitude: p.coords.latitude,
          longitude: p.coords.longitude,
        });
      },
      () => {
        setLocating(false);
        setError(t("onboarding.addressLocationDenied"));
      },
      { enableHighAccuracy: false, timeout: 7_500, maximumAge: 60_000 },
    );
  }

  function useTypedAddressOnly() {
    if (!canUseTypedOnly) return;
    setSelectedPlace(null);
    setAddressOnly(true);
    setResults([]);
    setError("");
    onAddressChange(trimmedValue);
  }

  function selectPlace(result: MapSearchResult) {
    const address = formatAddress(result);
    setSelectedPlace(result);
    setAddressOnly(false);
    setResults([]);
    setError("");
    onAddressChange(address);
    const fromHit = result.city ? cityIdFromAmapLabel(result.city) : null;
    if (fromHit) onCityChange?.(fromHit);
  }

  function reopenSearch() {
    clearSelection();
    if (trimmedValue) void runSearch(trimmedValue, "query");
  }

  // Debounced partial search — skip while a selection is locked in.
  useEffect(() => {
    const trimmed = value.trim();
    if (trimmed.length < 1) {
      if (searchMode === "query") setResults([]);
      clearSelection();
      return;
    }
    if (isLocked) return;

    let cancelled = false;
    const timer = window.setTimeout(() => {
      if (cancelled) return;
      void runSearch(trimmed, "query");
    }, 280);

    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
    // Intentionally depend on city/position so changing city re-runs search.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [
    value,
    cityId,
    position?.latitude,
    position?.longitude,
    addressOnly,
    selectedPlace?.id,
  ]);

  const showEmpty =
    !isLocked &&
    !loading &&
    !error &&
    results.length === 0 &&
    ((searchMode === "query" && trimmedValue.length >= 1) ||
      (searchMode === "nearby" && nearbyAttempted));

  const showUseTypedOption =
    canUseTypedOnly &&
    !isLocked &&
    !loading &&
    (showEmpty || results.length > 0 || hasLatin(trimmedValue));

  return (
    <div className="grid gap-2">
      <div className="flex gap-2">
        <Input
          id="address"
          type="text"
          value={value}
          onChange={(event) => {
            clearSelection();
            onAddressChange(event.target.value);
          }}
          placeholder={t("onboarding.addressPlaceholder")}
          maxLength={300}
          className="h-12 rounded-xl"
          disabled={disabled}
          autoComplete="street-address"
        />
        <Button
          type="button"
          size="icon"
          className="h-12 w-12 shrink-0 rounded-xl"
          aria-label={t("onboarding.import.searchButton")}
          disabled={disabled || trimmedValue.length < 1 || loading}
          onClick={() => {
            clearSelection();
            void runSearch(value, "query");
          }}
        >
          <Search className="h-4 w-4" />
        </Button>
      </div>

      {!isLocked ? (
        <Button
          type="button"
          variant="outline"
          className="h-11 w-full gap-2 sm:w-auto"
          disabled={disabled || locating || loading}
          onClick={locate}
        >
          <LocateFixed className="h-4 w-4" aria-hidden />
          {locating
            ? t("onboarding.addressLocating")
            : t("onboarding.import.useLocation")}
        </Button>
      ) : null}

      {!isLocked ? (
        <p className="m-0 text-xs text-muted-foreground">
          {t("onboarding.addressHint")}
        </p>
      ) : null}

      {selectedPlace ? (
        <div className="flex items-start gap-2 rounded-xl border border-border bg-muted/30 px-3 py-2.5">
          <Check
            className="mt-0.5 h-4 w-4 shrink-0 text-foreground"
            aria-hidden
          />
          <div className="min-w-0 flex-1">
            <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
              {t("onboarding.addressPlaceSelected")}
            </p>
            <p className="m-0 mt-1 text-sm font-medium text-foreground">
              {selectedPlace.name}
            </p>
            <p className="m-0 mt-0.5 text-xs text-muted-foreground">
              {formatAddress(selectedPlace)}
            </p>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="h-8 shrink-0 px-2 text-xs"
            disabled={disabled}
            onClick={reopenSearch}
          >
            {t("onboarding.addressChange")}
          </Button>
        </div>
      ) : null}

      {addressOnly ? (
        <div className="flex items-start gap-2 rounded-xl border border-border bg-muted/30 px-3 py-2.5">
          <Check
            className="mt-0.5 h-4 w-4 shrink-0 text-foreground"
            aria-hidden
          />
          <div className="min-w-0 flex-1">
            <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
              {t("onboarding.addressOnlyConfirmed")}
            </p>
            <p className="m-0 mt-1 text-sm font-medium text-foreground">
              {trimmedValue}
            </p>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="h-8 shrink-0 px-2 text-xs"
            disabled={disabled}
            onClick={reopenSearch}
          >
            {t("onboarding.addressChange")}
          </Button>
        </div>
      ) : null}

      {error && !isLocked ? (
        <p className="m-0 text-sm text-destructive">
          {error}{" "}
          <button
            type="button"
            className="underline underline-offset-2"
            onClick={() => {
              if (searchMode === "nearby" && position) {
                void runNearby(position);
              } else if (trimmedValue) {
                void runSearch(value, "query");
              }
            }}
          >
            {t("onboarding.import.retry")}
          </button>
        </p>
      ) : null}

      {showEmpty ? (
        <p className="m-0 text-sm text-muted-foreground">
          {t("onboarding.addressNoMapMatches")}
        </p>
      ) : null}

      {showUseTypedOption ? (
        <button
          type="button"
          className="flex w-full items-start gap-2 rounded-lg border border-dashed border-border bg-background p-3 text-left transition-colors hover:bg-muted/60"
          disabled={disabled}
          onClick={useTypedAddressOnly}
        >
          <MapPinOff
            className="mt-0.5 h-4 w-4 shrink-0 text-muted-foreground"
            aria-hidden
          />
          <span className="min-w-0 flex-1">
            <span className="block text-sm font-medium text-foreground">
              {t("onboarding.addressOnlyAction")}
            </span>
            <span className="mt-0.5 block text-xs text-muted-foreground">
              {t("onboarding.addressOnlyHint")}
            </span>
            <span className="mt-1 block truncate text-xs text-foreground/80">
              {trimmedValue}
            </span>
          </span>
        </button>
      ) : null}

      {!isLocked && results.length > 0 ? (
        <div
          className={cn(
            "grid gap-2 transition-opacity",
            loading ? "opacity-60" : "opacity-100",
          )}
          aria-busy={loading}
        >
          <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
            {t("onboarding.addressSuggestions")}
          </p>
          {results.map((result) => {
            const address = formatAddress(result);
            return (
              <button
                key={result.id}
                type="button"
                className="flex w-full items-start gap-2 rounded-lg border border-border bg-background p-3 text-left transition-colors hover:bg-muted/60"
                disabled={disabled}
                onClick={() => selectPlace(result)}
              >
                <MapPin
                  className="mt-0.5 h-4 w-4 shrink-0 text-muted-foreground"
                  aria-hidden
                />
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-medium text-foreground">
                    {result.name}
                  </span>
                  <span className="mt-0.5 block text-xs text-muted-foreground">
                    {address}
                  </span>
                </span>
              </button>
            );
          })}
        </div>
      ) : null}
    </div>
  );
}
