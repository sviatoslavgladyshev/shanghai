"use client";

import { CameraOff, Loader2, VideoOff } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { ScanTargetOverlay } from "@/components/scan/scan-target-overlay";
import { ScannerStatusPill } from "@/components/scan/scanner-status-pill";
import type { CameraFailureKind } from "@/lib/camera-errors";
import { cn } from "@/lib/utils";

export function MobileCameraViewport({
  readerId = "phone-qr-reader",
  status,
  statusLabel,
  statusBusy,
  failure,
  dimmed,
  helperText = "Поместите QR-код в рамку",
  onRetry,
  className,
}: {
  readerId?: string;
  status: "booting" | "ready" | "sending" | "error" | "hidden";
  statusLabel: string;
  statusBusy?: boolean;
  failure?: { kind: CameraFailureKind; title: string; description: string };
  dimmed?: boolean;
  helperText?: string;
  onRetry?: () => void;
  className?: string;
}) {
  const showOverlay = status === "ready" || status === "sending";
  const showReader = status !== "error" && status !== "hidden";

  return (
    <Card
      className={cn(
        "overflow-hidden rounded-2xl border-border bg-card p-2 shadow-sm sm:p-3",
        className,
      )}
    >
      <div
        className={cn(
          "relative mx-auto w-full overflow-hidden rounded-2xl border border-border bg-black",
          "aspect-[3/4] max-h-[min(62dvh,560px)] min-h-[280px]",
        )}
      >
        <div
          id={readerId}
          className={cn(
            "absolute inset-0 overflow-hidden rounded-2xl [&_video]:h-full [&_video]:w-full [&_video]:object-cover [&_video]:rounded-2xl",
            (!showReader || status === "booting") && "opacity-0",
            dimmed && "opacity-40",
          )}
        />

        {status === "booting" ? (
          <div className="absolute inset-0 z-10 flex flex-col items-center justify-center gap-2 rounded-2xl bg-muted">
            <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" aria-hidden />
            <p className="m-0 text-sm text-muted-foreground">Подключаем камеру…</p>
          </div>
        ) : null}

        {showOverlay ? (
          <>
            <ScanTargetOverlay
              className={cn(status === "sending" && "opacity-70")}
            />
            <ScannerStatusPill label={statusLabel} busy={statusBusy || status === "sending"} />
            <p className="pointer-events-none absolute inset-x-0 bottom-4 z-20 text-center text-xs font-medium text-white/90 drop-shadow">
              {helperText}
            </p>
          </>
        ) : null}

        {status === "error" && failure ? (
          <div className="absolute inset-0 z-20 flex flex-col items-center justify-center gap-3 rounded-2xl bg-muted px-5 text-center">
            {failure.kind === "permission-denied" ? (
              <VideoOff className="h-7 w-7 text-muted-foreground" aria-hidden />
            ) : (
              <CameraOff className="h-7 w-7 text-muted-foreground" aria-hidden />
            )}
            <div>
              <p className="m-0 text-sm font-semibold text-foreground">{failure.title}</p>
              <p className="mt-1.5 max-w-xs text-sm text-muted-foreground">
                {failure.description}
              </p>
            </div>
            {onRetry ? (
              <Button
                type="button"
                variant="outline"
                className="h-11 w-auto rounded-xl px-5"
                onClick={onRetry}
              >
                Повторить
              </Button>
            ) : null}
          </div>
        ) : null}
      </div>
    </Card>
  );
}
