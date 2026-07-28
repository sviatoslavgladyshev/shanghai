"use client";

import { CameraOff, Loader2, VideoOff } from "lucide-react";
import { Button } from "@/components/ui";
import type { CameraFailureKind } from "@/lib/camera-errors";
import { cn } from "@/lib/utils";

export function CameraViewport({
  mode,
  status,
  failure,
  onRetry,
  children,
}: {
  mode: "computer" | "phone";
  status: "initializing" | "active" | "error" | "hidden";
  failure?: { kind: CameraFailureKind; title: string; description: string };
  onRetry?: () => void;
  children?: React.ReactNode;
}) {
  if (mode !== "computer") return null;

  return (
    <div
      className={cn(
        "relative mx-auto h-[min(36vh,280px)] w-full overflow-hidden rounded-xl border border-border bg-muted",
      )}
    >
      <div
        id="ateno-qr-reader"
        className={cn(
          "absolute inset-0 [&_video]:h-full [&_video]:w-full [&_video]:object-cover",
          status === "error" && "invisible",
        )}
      />

      {status === "initializing" ? (
        <div className="absolute inset-0 z-10 flex flex-col items-center justify-center gap-2 bg-muted">
          <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" aria-hidden />
          <p className="m-0 text-xs text-muted-foreground">Подключаем камеру…</p>
        </div>
      ) : null}

      {status === "active" ? (
        <>
          <div
            className="pointer-events-none absolute inset-0 z-10 flex items-center justify-center"
            aria-hidden
          >
            <div className="relative h-[58%] max-h-[180px] w-[58%] max-w-[180px]">
              <span className="absolute left-0 top-0 h-5 w-5 rounded-tl-md border-l-2 border-t-2 border-primary" />
              <span className="absolute right-0 top-0 h-5 w-5 rounded-tr-md border-r-2 border-t-2 border-primary" />
              <span className="absolute bottom-0 left-0 h-5 w-5 rounded-bl-md border-b-2 border-l-2 border-primary" />
              <span className="absolute bottom-0 right-0 h-5 w-5 rounded-br-md border-b-2 border-r-2 border-primary" />
              <span className="scan-line absolute left-[8%] right-[8%] top-[18%] h-px bg-primary/70" />
            </div>
          </div>
          <div
            className="absolute left-2.5 top-2.5 z-20 rounded-full border border-border bg-card/90 px-2 py-0.5 text-[11px] font-medium text-foreground shadow-sm"
            aria-live="polite"
          >
            Поиск кода…
          </div>
        </>
      ) : null}

      {status === "error" && failure ? (
        <div className="absolute inset-0 z-10 flex flex-col items-center justify-center gap-2 bg-muted px-4 text-center">
          {failure.kind === "permission-denied" ? (
            <VideoOff className="h-6 w-6 text-muted-foreground" aria-hidden />
          ) : (
            <CameraOff className="h-6 w-6 text-muted-foreground" aria-hidden />
          )}
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">{failure.title}</p>
            <p className="mt-1 max-w-sm text-xs text-muted-foreground">{failure.description}</p>
          </div>
          {onRetry ? (
            <Button type="button" variant="outline" size="sm" className="w-auto px-3" onClick={onRetry}>
              Повторить
            </Button>
          ) : null}
        </div>
      ) : null}

      {children}
    </div>
  );
}
