"use client";

import { useEffect, useState } from "react";
import { MapPin } from "lucide-react";
import { apiFetch } from "@/lib/api";
import {
  AMAP_CITY_LABELS,
  cityIdFromValue,
  type ChinaCityId,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import type { MapSearchResult } from "@/components/onboarding/amap-import/types";

export function ManualNameAmapSuggestions({
  query,
  city,
  onSelect,
}: {
  query: string;
  city?: string;
  onSelect: (result: MapSearchResult) => void;
}) {
  const t = useT();
  const [results, setResults] = useState<MapSearchResult[]>([]);
  const [loading, setLoading] = useState(false);
  const [selectingId, setSelectingId] = useState<string | null>(null);

  useEffect(() => {
    const trimmed = query.trim();
    if (trimmed.length < 2) {
      setResults([]);
      setLoading(false);
      return;
    }

    let cancelled = false;
    const timer = window.setTimeout(() => {
      void (async () => {
        setLoading(true);
        try {
          const params = new URLSearchParams({
            q: trimmed,
            pageSize: "5",
          });
          const cityId = city ? cityIdFromValue(city) : null;
          if (cityId) {
            params.set("city", AMAP_CITY_LABELS[cityId as ChinaCityId]);
          } else {
            params.set("city", AMAP_CITY_LABELS.shanghai);
          }
          const hits = await apiFetch<MapSearchResult[]>(
            `/business/amap/search?${params.toString()}`,
          );
          if (!cancelled) setResults(Array.isArray(hits) ? hits : []);
        } catch {
          if (!cancelled) setResults([]);
        } finally {
          if (!cancelled) setLoading(false);
        }
      })();
    }, 350);

    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [query, city]);

  if (query.trim().length < 2) return null;
  // Stay quiet while the first request is in flight — no spinner, no empty state flash.
  if (loading && results.length === 0) return null;
  if (!loading && results.length === 0) return null;

  return (
    <div className="grid gap-2 rounded-xl border border-border bg-muted/20 p-3">
      <p className="m-0 text-xs font-semibold uppercase tracking-wide text-muted-foreground">
        {t("onboarding.mapSuggestions")}
      </p>
      <p className="m-0 text-xs text-muted-foreground">
        {t("onboarding.mapSuggestionsHint")}
      </p>
      <div
        className={cn(
          "grid gap-2 transition-opacity",
          loading ? "opacity-60" : "opacity-100",
        )}
        aria-busy={loading}
      >
        {results.map((result) => (
          <button
            key={result.id}
            type="button"
            className={cn(
              "flex w-full items-start gap-2 rounded-lg border border-border bg-background p-3 text-left transition-colors hover:bg-muted/60 disabled:opacity-60",
              selectingId === result.id && "border-primary/50 bg-primary/5",
            )}
            disabled={selectingId != null}
            onClick={() => {
              setSelectingId(result.id);
              onSelect(result);
            }}
          >
            <MapPin
              className="mt-0.5 h-4 w-4 shrink-0 text-muted-foreground"
              aria-hidden
            />
            <span className="min-w-0 flex-1">
              <span className="block text-sm font-medium text-foreground">
                {result.name}
              </span>
              {result.nameZh && result.nameZh !== result.name ? (
                <span className="mt-0.5 block text-xs text-muted-foreground">
                  {result.nameZh}
                </span>
              ) : null}
              <span className="mt-0.5 block text-xs text-muted-foreground">
                {[result.address, result.district, result.city]
                  .filter(Boolean)
                  .join(" · ")}
              </span>
            </span>
            <span className="inline-flex h-8 shrink-0 items-center rounded-md border border-border px-2.5 text-xs font-medium">
              {t("onboarding.import.select")}
            </span>
          </button>
        ))}
      </div>
    </div>
  );
}
