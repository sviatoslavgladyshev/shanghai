"use client";

import { MapPin, Phone } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import type { MapSearchResult } from "./types";

export function AmapSearchResultCard({
  result,
  onSelect,
  loading,
}: {
  result: MapSearchResult;
  onSelect: () => void;
  loading?: boolean;
}) {
  const t = useT();
  return (
    <Card
      className={cn(
        "flex items-start gap-3 p-4 transition-opacity",
        loading && "opacity-70",
      )}
    >
      <MapPin className="mt-1 h-5 w-5 shrink-0 text-muted-foreground" />
      <div className="min-w-0 flex-1">
        <p className="m-0 font-medium">{result.name}</p>
        {result.nameZh ? (
          <p className="m-0 text-sm text-muted-foreground">{result.nameZh}</p>
        ) : null}
        <p className="mt-1 text-sm text-muted-foreground">{result.address}</p>
        <p className="mt-1 text-xs text-muted-foreground">
          {[
            result.categoryName,
            result.district,
            result.distanceMeters != null
              ? `${Math.round(result.distanceMeters)} m`
              : null,
          ]
            .filter(Boolean)
            .join(" · ")}
        </p>
        {result.telephone ? (
          <p className="mt-1 flex items-center gap-1 text-xs text-muted-foreground">
            <Phone className="h-3 w-3" />
            {result.telephone}
          </p>
        ) : null}
      </div>
      <Button type="button" size="sm" disabled={loading} onClick={onSelect}>
        {t("onboarding.import.select")}
      </Button>
    </Card>
  );
}
