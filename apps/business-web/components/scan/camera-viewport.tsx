"use client";

import { CameraOff, Loader2, ScanLine, VideoOff } from "lucide-react";
import { Button } from "@/components/ui";
import { ScanTargetOverlay } from "@/components/scan/scan-target-overlay";
import { ScannerStatusPill } from "@/components/scan/scanner-status-pill";
import type { CameraFailureKind } from "@/lib/camera-errors";
import { cn } from "@/lib/utils";

export function CameraViewport({
  mode,
  status,
  failure,
  onRetry,
  readerId = "ateno-qr-reader",
  statusLabel = "Ищем QR-код",
  statusBusy,
  className,
  children,
}: {
  mode: "computer" | "phone";
  status: "initializing" | "active" | "error" | "hidden";
  failure?: { kind: CameraFailureKind; title: string; description: string };
  onRetry?: () => void;
  readerId?: string;
  statusLabel?: string;
  statusBusy?: boolean;
  className?: string;
  children?: React.ReactNode;
}) {
  if (mode !== "computer") return null;

  return (
    <div className={cn("flex h-full min-h-0 min-w-0 flex-col", className)}>
      <div
        className={cn(
          "relative min-h-0 w-full flex-1 overflow-hidden rounded-2xl border border-border bg-black",
        )}
      >
        <div
          key={readerId}
          id={readerId}
          className={cn(
            "absolute inset-0 overflow-hidden rounded-2xl [&_video]:h-full [&_video]:w-full [&_video]:object-cover [&_video]:rounded-2xl",
            (status === "error" || status === "initializing") && "opacity-0",
          )}
        />

        {status === "initializing" ? (
          <div className="absolute inset-0 z-10 flex flex-col items-center justify-center gap-2 rounded-2xl bg-muted">
            <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" aria-hidden />
            <p className="m-0 text-sm text-muted-foreground">Подключаем камеру…</p>
          </div>
        ) : null}

        {status === "active" ? (
          <>
            <ScanTargetOverlay />
            <ScannerStatusPill label={statusLabel} busy={statusBusy} />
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
              <p className="mt-1.5 max-w-sm text-sm text-muted-foreground">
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

        {children}
      </div>

      {status === "active" || status === "initializing" ? (
        <div className="flex shrink-0 items-center gap-2 px-1 pt-2.5 text-sm text-muted-foreground">
          <ScanLine className="h-4 w-4 shrink-0" aria-hidden />
          <span>Поместите QR-код в рамку</span>
        </div>
      ) : null}
    </div>
  );
}
