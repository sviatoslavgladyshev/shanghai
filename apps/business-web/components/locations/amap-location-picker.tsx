"use client";

import { useEffect, useId, useRef, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { Loader2, MapPin, Search } from "lucide-react";
import { apiFetch } from "@/lib/api";
import { loadAmapJs } from "@/lib/amap-js";
import { cn } from "@/lib/utils";

export type AmapPlaceSuggestion = {
  id: string;
  name: string;
  address: string;
  district?: string;
  city?: string;
  latitude: number;
  longitude: number;
};

type MapConfig = {
  enabled: boolean;
  webKey: string | null;
  securityCode: string | null;
  searchEnabled: boolean;
};

type AmapLocationValue = {
  name?: string;
  address: string;
  latitude: number | null;
  longitude: number | null;
  amapPlaceId: string | null;
};

export function AmapLocationPicker({
  businessId,
  value,
  cityHint,
  disabled,
  onChange,
}: {
  businessId?: string;
  value: AmapLocationValue;
  cityHint?: string;
  disabled?: boolean;
  onChange: (next: AmapLocationValue & { name?: string }) => void;
}) {
  const mapDomId = useId().replace(/:/g, "");
  const mapRef = useRef<HTMLDivElement | null>(null);
  const mapInstance = useRef<{
    map: InstanceType<NonNullable<typeof window.AMap>["Map"]>;
    marker: unknown;
  } | null>(null);
  const [query, setQuery] = useState("");
  const [results, setResults] = useState<AmapPlaceSuggestion[]>([]);
  const [searching, setSearching] = useState(false);
  const [searchError, setSearchError] = useState("");
  const [open, setOpen] = useState(false);

  const mapConfig = useQuery({
    queryKey: ["business", "amap", "map-config"],
    queryFn: () => apiFetch<MapConfig>("/business/amap/map-config"),
    staleTime: 60_000,
  });

  useEffect(() => {
    const q = query.trim();
    if (q.length < 2 || !mapConfig.data?.searchEnabled || disabled) {
      setResults([]);
      setSearching(false);
      return;
    }
    let cancelled = false;
    setSearching(true);
    setSearchError("");
    const timer = window.setTimeout(() => {
      void (async () => {
        try {
          const params = new URLSearchParams({ q });
          if (cityHint?.trim()) params.set("city", cityHint.trim());
          if (businessId) params.set("businessId", businessId);
          const places = await apiFetch<AmapPlaceSuggestion[]>(
            `/business/amap/search?${params.toString()}`,
          );
          if (!cancelled) {
            setResults(places);
            setOpen(true);
          }
        } catch (error) {
          if (!cancelled) {
            setResults([]);
            setSearchError(
              error instanceof Error ? error.message : "Search failed",
            );
          }
        } finally {
          if (!cancelled) setSearching(false);
        }
      })();
    }, 280);
    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [query, cityHint, businessId, mapConfig.data?.searchEnabled, disabled]);

  useEffect(() => {
    const webKey = mapConfig.data?.webKey;
    const lat = value.latitude;
    const lng = value.longitude;
    if (!webKey || lat == null || lng == null || !mapRef.current) {
      if (mapInstance.current) {
        mapInstance.current.map.destroy();
        mapInstance.current = null;
      }
      return;
    }

    let cancelled = false;
    void loadAmapJs(webKey, mapConfig.data?.securityCode)
      .then(() => {
        if (cancelled || !window.AMap || !mapRef.current) return;
        if (!mapInstance.current) {
          const map = new window.AMap.Map(mapRef.current, {
            zoom: 16,
            center: [lng, lat],
            viewMode: "2D",
          });
          const marker = new window.AMap.Marker({ position: [lng, lat] });
          map.add(marker);
          mapInstance.current = { map, marker };
        } else {
          mapInstance.current.map.setZoom(16);
          mapInstance.current.map.setCenter([lng, lat]);
          mapInstance.current.map.remove(mapInstance.current.marker);
          const marker = new window.AMap.Marker({ position: [lng, lat] });
          mapInstance.current.map.add(marker);
          mapInstance.current.marker = marker;
        }
      })
      .catch(() => {
        /* map preview optional when SDK fails */
      });

    return () => {
      cancelled = true;
    };
  }, [
    mapConfig.data?.webKey,
    mapConfig.data?.securityCode,
    value.latitude,
    value.longitude,
  ]);

  useEffect(() => {
    return () => {
      if (mapInstance.current) {
        mapInstance.current.map.destroy();
        mapInstance.current = null;
      }
    };
  }, []);

  function pick(place: AmapPlaceSuggestion) {
    onChange({
      name: place.name,
      address: place.address,
      latitude: place.latitude,
      longitude: place.longitude,
      amapPlaceId: place.id,
    });
    setQuery(place.name);
    setOpen(false);
    setResults([]);
  }

  const hasPoint = value.latitude != null && value.longitude != null;
  const searchEnabled = Boolean(mapConfig.data?.searchEnabled);
  const mapEnabled = Boolean(mapConfig.data?.enabled && mapConfig.data.webKey);

  return (
    <div className="space-y-3">
      <div className="relative">
        <label className="mb-1.5 block text-sm font-medium text-foreground">
          Поиск адреса на карте
        </label>
        <div className="relative">
          <Search
            className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            aria-hidden
          />
          <input
            type="search"
            value={query}
            disabled={disabled || !searchEnabled}
            placeholder={
              searchEnabled
                ? "Например: Shanghai Tower, 静安寺…"
                : "Поиск адресов пока недоступен"
            }
            className="auth-input h-11 w-full rounded-lg border border-border bg-background pl-9 pr-10 text-sm outline-none focus-visible:border-ring focus-visible:ring-2 focus-visible:ring-ring/20 disabled:opacity-60"
            onChange={(event) => setQuery(event.target.value)}
            onFocus={() => {
              if (results.length) setOpen(true);
            }}
            onBlur={() => {
              window.setTimeout(() => setOpen(false), 150);
            }}
          />
          {searching ? (
            <Loader2
              className="absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 animate-spin text-muted-foreground"
              aria-hidden
            />
          ) : null}
        </div>
        {searchError ? (
          <p className="m-0 mt-1.5 text-xs text-destructive">{searchError}</p>
        ) : null}
        {open && results.length > 0 ? (
          <ul className="absolute z-30 mt-1 max-h-56 w-full overflow-auto rounded-xl border border-border bg-card p-1 shadow-lg">
            {results.map((place) => (
              <li key={place.id}>
                <button
                  type="button"
                  className="flex w-full items-start gap-2 rounded-lg px-2.5 py-2 text-left hover:bg-muted"
                  onMouseDown={(event) => event.preventDefault()}
                  onClick={() => pick(place)}
                >
                  <MapPin className="mt-0.5 h-4 w-4 shrink-0 text-muted-foreground" />
                  <span className="min-w-0">
                    <span className="block text-sm font-medium text-foreground">
                      {place.name}
                    </span>
                    <span className="block text-xs text-muted-foreground">
                      {place.address}
                    </span>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        ) : null}
      </div>

      <div
        className={cn(
          "overflow-hidden rounded-xl border border-border bg-muted/30",
          hasPoint ? "h-52" : "h-28",
        )}
      >
        {hasPoint && mapEnabled ? (
          <div ref={mapRef} id={`amap-${mapDomId}`} className="h-full w-full" />
        ) : hasPoint ? (
          <a
            href={`https://uri.amap.com/marker?position=${value.longitude},${value.latitude}&name=${encodeURIComponent(value.address || "Location")}`}
            target="_blank"
            rel="noreferrer"
            className="flex h-full flex-col items-center justify-center gap-1 px-4 text-center text-sm text-foreground no-underline hover:bg-muted/50"
          >
            <MapPin className="h-5 w-5" aria-hidden />
            <span>
              {value.latitude!.toFixed(5)}, {value.longitude!.toFixed(5)}
            </span>
            <span className="text-xs text-muted-foreground">
              Открыть на карте
            </span>
          </a>
        ) : (
          <div className="flex h-full flex-col items-center justify-center gap-1 px-4 text-center text-sm text-muted-foreground">
            <MapPin className="h-5 w-5" aria-hidden />
            <span>Выберите место из поиска — точка появится на карте</span>
          </div>
        )}
      </div>
    </div>
  );
}
