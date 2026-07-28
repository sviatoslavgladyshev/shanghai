"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Html5Qrcode } from "html5-qrcode";
import QRCode from "qrcode";
import { useEffect, useRef, useState } from "react";
import { Alert, Badge } from "@/components/ui";
import { CameraViewport } from "@/components/scan/camera-viewport";
import { ManualCodeForm } from "@/components/scan/manual-code-form";
import { PhonePairPanel } from "@/components/scan/phone-pair-panel";
import {
  ScanResultCard,
  ScannerEmptyState,
  ScannerResultPanel,
  type CouponLookup,
  type ScanPreview,
} from "@/components/scan/scan-result-card";
import { ScannerModeTabs } from "@/components/scan/scanner-mode-tabs";
import { ScannerShell } from "@/components/scan/scanner-shell";
import { apiFetch, type Booking, PortalApiError } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import {
  cameraStatusBadge,
  classifyCameraError,
  type CameraFailureKind,
} from "@/lib/camera-errors";
import { cn } from "@/lib/utils";

type ScanSession = {
  id: string;
  token: string;
  status: string;
  last_payload?: string | null;
  last_scanned_at?: string | null;
  expires_at: string;
};

type CameraUiState =
  | { phase: "initializing" }
  | { phase: "active" }
  | { phase: "error"; kind: CameraFailureKind; title: string; description: string };

function parseScanPayload(raw: string) {
  const value = raw.trim();
  if (/^ateno:booking:/i.test(value) || /^AT-/i.test(value)) {
    return { kind: "booking" as const, code: value };
  }
  if (/^ateno:coupon/i.test(value) || value.length >= 3) {
    return { kind: "coupon" as const, code: value };
  }
  return { kind: "unknown" as const, code: value };
}

function friendlyLookupError(e: unknown, kind: "booking" | "coupon" | "unknown") {
  if (e instanceof PortalApiError) {
    if (e.status === 404) {
      if (kind === "booking") {
        return "Код не найден. Проверьте значение и попробуйте снова.";
      }
      if (kind === "coupon") {
        return "Код не найден. Проверьте значение и попробуйте снова.";
      }
      return "Код не найден. Проверьте значение и попробуйте снова.";
    }
    const message = e.message.toLowerCase();
    if (message.includes("expired") || message.includes("истёк") || message.includes("истек")) {
      return "Срок действия этого кода истёк.";
    }
    if (message.includes("used") || message.includes("redeem") || message.includes("использован")) {
      return "Этот купон уже использован.";
    }
    return e.message;
  }
  if (e instanceof Error) {
    if (/network|fetch|failed to fetch/i.test(e.message)) {
      return "Не удалось выполнить поиск. Проверьте соединение и повторите попытку.";
    }
    return e.message;
  }
  return "Не удалось распознать код";
}

async function stopScanner(scanner: Html5Qrcode | null) {
  if (!scanner) return;
  try {
    const state = scanner.getState?.();
    if (state === 2 || state === 3 || (scanner as { isScanning?: boolean }).isScanning) {
      await scanner.stop();
    }
  } catch {
    try {
      await scanner.stop();
    } catch {
      // already stopped
    }
  }
  try {
    scanner.clear();
  } catch {
    // ignore clear races
  }
}

export function ScanPanel({ enabled }: { enabled: boolean }) {
  const businessId = useBusiness().activeBusinessId;
  const qc = useQueryClient();
  const [mode, setMode] = useState<"computer" | "phone">("computer");
  const [manual, setManual] = useState("");
  const [error, setError] = useState("");
  const [preview, setPreview] = useState<ScanPreview | null>(null);
  const [searching, setSearching] = useState(false);
  const [actionSuccess, setActionSuccess] = useState<string | null>(null);
  const [camera, setCamera] = useState<CameraUiState>({ phase: "initializing" });
  const [cameraRetry, setCameraRetry] = useState(0);
  const [session, setSession] = useState<ScanSession | null>(null);
  const [pairQr, setPairQr] = useState("");
  const [phoneStatus, setPhoneStatus] = useState("Ожидаем сканирование с телефона…");
  const scannerRef = useRef<Html5Qrcode | null>(null);
  const lastScanRef = useRef("");
  const lookupInFlightRef = useRef(false);
  const lastPhonePayloadRef = useRef("");
  const sessionTokenRef = useRef<string>("");
  const businessIdRef = useRef(businessId);
  businessIdRef.current = businessId;

  async function lookup(raw: string, source: "computer" | "phone" = "computer") {
    const activeBusinessId = businessIdRef.current;
    if (!activeBusinessId || !enabled) return;
    if (lookupInFlightRef.current) return;
    lookupInFlightRef.current = true;
    const parsed = parseScanPayload(raw);
    setError("");
    setActionSuccess(null);
    setPreview(null);
    setSearching(true);
    if (source === "phone") {
      setPhoneStatus("Код получен — ищем в системе…");
    }
    try {
      if (parsed.kind === "booking") {
        const code = encodeURIComponent(parsed.code.replace(/^ateno:booking:/i, ""));
        const booking = await apiFetch<Booking>(
          `/business/bookings/by-code/${code}?businessId=${activeBusinessId}`,
        );
        if (!booking || typeof booking !== "object" || Array.isArray(booking) || !booking.status) {
          throw new Error("Некорректный ответ при поиске бронирования");
        }
        setPreview({ kind: "booking", booking, payload: raw });
        if (source === "phone") setPhoneStatus("Готово — бронь найдена");
        return;
      }
      if (parsed.kind === "unknown") {
        setPreview({
          kind: "unresolved",
          payload: raw,
          detail: "Проверьте формат кода.",
        });
        if (source === "phone") setPhoneStatus("Код получен, но формат неизвестен");
        return;
      }
      const code = encodeURIComponent(parsed.code);
      const coupon = await apiFetch<CouponLookup>(
        `/business/coupons/by-code/${code}?businessId=${activeBusinessId}`,
      );
      const claimMatch = parsed.code.match(/^ateno:coupon-claim:[^:]+:([^:]+)$/i);
      setPreview({
        kind: "coupon",
        coupon,
        payload: parsed.code,
        customerId: claimMatch?.[1] ?? coupon.claim?.customer_id,
      });
      if (source === "phone") setPhoneStatus("Готово — купон найден");
    } catch (e) {
      const detail = friendlyLookupError(e, parsed.kind);
      setPreview({ kind: "unresolved", payload: raw, detail });
      setError(detail);
      if (source === "phone") setPhoneStatus("Код получен — запись не найдена");
    } finally {
      setSearching(false);
      lookupInFlightRef.current = false;
    }
  }

  const startPhoneSession = useMutation({
    mutationFn: () =>
      apiFetch<ScanSession>(`/business/scan-sessions`, {
        method: "POST",
        body: JSON.stringify({ businessId }),
      }),
    onSuccess: async (row) => {
      sessionTokenRef.current = row.token;
      setSession(row);
      lastPhonePayloadRef.current = row.last_payload ?? "";
      setPhoneStatus("Ожидаем сканирование с телефона…");
      const url = `${window.location.origin}/scan/phone?token=${encodeURIComponent(row.token)}`;
      setPairQr(await QRCode.toDataURL(url, { width: 240, margin: 1 }));
      setError("");
    },
    onError: (e: Error) => setError(e.message),
  });

  useEffect(() => {
    if (mode !== "phone" || !enabled || !businessId) return;
    if (!session) startPhoneSession.mutate();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mode, enabled, businessId]);

  useQuery({
    queryKey: ["scan-session", session?.id],
    queryFn: async () => {
      const row = await apiFetch<ScanSession>(
        `/business/scan-sessions/${session!.id}?businessId=${businessId}`,
      );
      const token = row.token || sessionTokenRef.current;
      if (token) sessionTokenRef.current = token;
      setSession({ ...row, token });
      if (row.last_payload && row.last_payload !== lastPhonePayloadRef.current) {
        lastPhonePayloadRef.current = row.last_payload;
        void lookup(row.last_payload, "phone");
      }
      return row;
    },
    enabled: enabled && mode === "phone" && !!session?.id && !!businessId,
    refetchInterval: mode === "phone" && session ? 1500 : false,
    retry: 1,
  });

  useEffect(() => {
    if (!enabled || !businessId || mode !== "computer") return;
    let cancelled = false;
    setCamera({ phase: "initializing" });

    async function startCamera() {
      const previous = scannerRef.current;
      scannerRef.current = null;
      if (previous) {
        await stopScanner(previous);
        // Give the browser a beat to release the media stream.
        await new Promise((resolve) => window.setTimeout(resolve, 200));
      }
      if (cancelled) return;

      const readerId = `ateno-qr-reader-${cameraRetry}`;
      const el = document.getElementById(readerId);
      if (!el) {
        setCamera({
          phase: "error",
          kind: "unknown",
          title: "Не удалось запустить камеру",
          description: "Область камеры не готова. Нажмите «Повторить».",
        });
        return;
      }
      el.innerHTML = "";

      const scanner = new Html5Qrcode(readerId);
      scannerRef.current = scanner;
      try {
        await scanner.start(
          { facingMode: "environment" },
          { fps: 8, qrbox: { width: 220, height: 220 } },
          (decoded) => {
            if (cancelled) return;
            if (decoded === lastScanRef.current) return;
            if (lookupInFlightRef.current) return;
            lastScanRef.current = decoded;
            void lookup(decoded, "computer");
          },
          () => undefined,
        );
        if (cancelled) {
          await stopScanner(scanner);
          return;
        }
        setCamera({ phase: "active" });
      } catch (e: unknown) {
        if (cancelled) return;
        const classified = classifyCameraError(e);
        setCamera({
          phase: "error",
          kind: classified.kind,
          title: classified.title,
          description: classified.description,
        });
      }
    }

    void startCamera();

    return () => {
      cancelled = true;
      const active = scannerRef.current;
      scannerRef.current = null;
      void stopScanner(active);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [enabled, businessId, mode, cameraRetry]);

  const checkIn = useMutation({
    mutationFn: (confirmationCode: string) =>
      apiFetch(`/business/bookings/check-in`, {
        method: "POST",
        body: JSON.stringify({ businessId, confirmationCode }),
      }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["business", businessId, "bookings"] });
      setPreview(null);
      setActionSuccess("Гость отмечен как прибывший");
      lastScanRef.current = "";
    },
    onError: (e: Error) => setError(e.message),
  });

  const redeem = useMutation({
    mutationFn: (input: { code: string; customerId?: string; couponId: string }) =>
      apiFetch(`/business/coupons/redeem`, {
        method: "POST",
        body: JSON.stringify({
          businessId,
          code: input.code,
          couponId: input.couponId,
          customerId: input.customerId,
        }),
      }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["business", businessId, "coupons"] });
      setPreview(null);
      setActionSuccess("Купон успешно применён");
      lastScanRef.current = "";
    },
    onError: (e: Error) => setError(e.message),
  });

  function resetForNextScan() {
    setPreview(null);
    setActionSuccess(null);
    setError("");
    setManual("");
    lastScanRef.current = "";
  }

  const pairToken = session?.token || sessionTokenRef.current;
  const cameraBadge = cameraStatusBadge(
    mode,
    mode === "phone"
      ? "idle"
      : camera.phase === "error"
        ? camera.kind
        : camera.phase,
  );

  const viewportStatusLabel =
    searching || preview
      ? "Код найден"
      : camera.phase === "initializing"
        ? "Подключаем…"
        : "Ищем QR-код";

  return (
    <div className="flex min-h-0 w-full min-w-0 flex-1 flex-col gap-3">
      <header className="shrink-0 space-y-0.5">
        <h1 className="m-0 text-lg font-semibold tracking-tight text-foreground sm:text-xl">
          Сканер
        </h1>
        <p className="m-0 text-sm text-muted-foreground">
          Сканируйте QR-код бронирования или купона.
        </p>
      </header>

      <ScannerShell className="flex min-h-0 flex-1 flex-col">
        <div className="flex shrink-0 flex-wrap items-center justify-between gap-3 p-3 sm:px-4 sm:pt-4 sm:pb-3">
          <ScannerModeTabs value={mode} onValueChange={setMode} />
          <Badge
            className={cn(
              "shrink-0 rounded-full border",
              cameraBadge.tone === "ok" &&
                "border-emerald-500/20 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300",
              cameraBadge.tone === "warn" &&
                "border-amber-500/20 bg-amber-500/10 text-amber-700 dark:text-amber-300",
            )}
          >
            {cameraBadge.label}
          </Badge>
        </div>

        <div className="grid min-h-0 min-w-0 flex-1 gap-3 px-3 pb-3 sm:gap-4 sm:px-4 min-[1000px]:grid-cols-2 min-[1000px]:items-stretch">
          <div className="flex min-h-0 min-w-0 flex-col overflow-hidden rounded-2xl border border-border bg-muted/20 p-3">
            {mode === "computer" ? (
              <CameraViewport
                mode="computer"
                readerId={`ateno-qr-reader-${cameraRetry}`}
                statusLabel={viewportStatusLabel}
                statusBusy={searching}
                className="min-h-[240px]"
                status={
                  camera.phase === "initializing"
                    ? "initializing"
                    : camera.phase === "active"
                      ? "active"
                      : "error"
                }
                failure={
                  camera.phase === "error"
                    ? {
                        kind: camera.kind,
                        title: camera.title,
                        description: camera.description,
                      }
                    : undefined
                }
                onRetry={() => {
                  setCamera({ phase: "initializing" });
                  lastScanRef.current = "";
                  setCameraRetry((value) => value + 1);
                }}
              />
            ) : (
              <PhonePairPanel
                pairQr={pairQr}
                pairToken={pairToken}
                expiresAt={session?.expires_at}
                status={phoneStatus}
                regenerating={startPhoneSession.isPending}
                className="min-h-0 flex-1"
                onRegenerate={() => {
                  setSession(null);
                  setPairQr("");
                  setPreview(null);
                  setActionSuccess(null);
                  setPhoneStatus("Создаём новую ссылку…");
                  startPhoneSession.mutate();
                }}
              />
            )}
          </div>

          <ScannerResultPanel>
            {!preview && !searching && !actionSuccess ? (
              <ScannerEmptyState phoneMode={mode === "phone"} />
            ) : (
              <ScanResultCard
                preview={preview}
                searching={searching}
                actionSuccess={actionSuccess}
                checkInPending={checkIn.isPending}
                redeemPending={redeem.isPending}
                onCheckIn={(code) => checkIn.mutate(code)}
                onRedeem={(input) => redeem.mutate(input)}
                onScanNext={resetForNextScan}
              />
            )}
          </ScannerResultPanel>
        </div>

        <div className="shrink-0 border-t border-border bg-muted/20 p-3 sm:px-5 sm:py-3.5">
          <ManualCodeForm
            value={manual}
            onChange={setManual}
            pending={searching}
            autoFocus={mode === "computer" && camera.phase === "error"}
            fieldError={error && !preview ? error : undefined}
            onSubmit={(value) => void lookup(value, "computer")}
          />
          {error && preview?.kind !== "unresolved" ? (
            <div className="mt-3">
              <Alert className="rounded-xl">{error}</Alert>
            </div>
          ) : null}
        </div>
      </ScannerShell>
    </div>
  );
}
