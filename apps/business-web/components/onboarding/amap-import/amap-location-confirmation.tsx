"use client";

import { useEffect, useRef, useState } from "react";
import { ArrowLeft, Check, MapPin } from "lucide-react";
import { Button } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useT } from "@/lib/i18n";
import { loadAmapJs } from "@/lib/amap-js";
import type { MapConfig } from "./types";

export function AmapLocationConfirmation({
  latitude,
  longitude,
  poi,
  onConfirm,
  onSearchAgain,
}: {
  latitude: number;
  longitude: number;
  poi?: {
    name?: string | null;
    nameZh?: string | null;
    address?: string | null;
    telephone?: string | null;
    categoryName?: string | null;
    city?: string | null;
    district?: string | null;
    openingHours?: string | null;
  };
  onConfirm: (
    latitude: number,
    longitude: number,
    adjusted: boolean,
  ) => void;
  onSearchAgain: () => void;
}) {
  const t = useT(); const ref = useRef<HTMLDivElement>(null); const [point, setPoint] = useState({ latitude, longitude }); const [sdkFailed, setSdkFailed] = useState(false);
  useEffect(() => {
    let map: { add: (overlay: unknown) => void; destroy: () => void } | undefined; let cancelled = false;
    void apiFetch<MapConfig>("/business/amap/map-config").then(async (config) => {
      if (!config.enabled || !config.webKey || !ref.current) throw new Error("Map unavailable");
      await loadAmapJs(config.webKey, config.securityCode);
      if (cancelled || !window.AMap || !ref.current) return;
      map = new window.AMap.Map(ref.current, { center: [point.longitude, point.latitude], zoom: 16, viewMode: "2D" });
      const marker = new window.AMap.Marker({ position: [point.longitude, point.latitude], draggable: true });
      marker.on?.("dragend", (event) => setPoint({ latitude: event.lnglat.getLat(), longitude: event.lnglat.getLng() }));
      map.add(marker);
    }).catch(() => setSdkFailed(true));
    return () => { cancelled = true; map?.destroy(); };
  // Initial selected coordinates establish the map.
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const adjusted = point.latitude !== latitude || point.longitude !== longitude;
  const title = poi?.nameZh || poi?.name || "";
  const categoryLine = [
    poi?.categoryName,
    poi?.district,
    poi?.city,
  ].filter(Boolean).join(" · ");

  return <div className="grid gap-5"><div><h1 className="m-0 text-2xl font-semibold">{t("onboarding.import.confirmTitle")}</h1><p className="mt-2 text-sm text-muted-foreground">{t("onboarding.import.confirmBody")}</p></div>
    <div className="overflow-hidden rounded-xl border border-border bg-muted/30">{sdkFailed ? <div className="flex h-56 flex-col items-center justify-center gap-2 text-sm text-muted-foreground"><MapPin className="h-6 w-6" />{t("onboarding.import.moveMarker")}</div> : <div ref={ref} className="h-56 w-full" />}</div>
    {poi ? (
      <div className="grid gap-1 text-sm">
        {title ? <p className="font-medium">{title}</p> : null}
        {poi.address ? <p className="text-muted-foreground">{poi.address}</p> : null}
        {poi.telephone ? <p className="text-muted-foreground">{poi.telephone}</p> : null}
        {poi.openingHours ? (
          <p className="text-muted-foreground">{poi.openingHours}</p>
        ) : null}
        {categoryLine ? (
          <p className="text-muted-foreground">{categoryLine}</p>
        ) : null}
      </div>
    ) : null}
    {/* Coordinates are intentionally not shown: they are confusing for owners.
        The UI focuses on address/name/category while still storing adjusted coords. */}
    <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between"><Button type="button" variant="outline" onClick={onSearchAgain}><ArrowLeft className="h-4 w-4" />{t("onboarding.import.searchAgain")}</Button><Button type="button" onClick={() => onConfirm(point.latitude, point.longitude, adjusted)}><span className="inline-flex items-center gap-2">{t("onboarding.import.confirmLocation")}<Check className="h-4 w-4" /></span></Button></div>
  </div>;
}
