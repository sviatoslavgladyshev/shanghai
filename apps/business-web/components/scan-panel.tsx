"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import { Html5Qrcode } from "html5-qrcode";
import QRCode from "qrcode";
import { useEffect, useRef, useState } from "react";
import {
  Alert,
  Badge,
  Button,
  Card,
} from "@/components/ui";
import { CameraViewport } from "@/components/scan/camera-viewport";
import { ManualCodeForm } from "@/components/scan/manual-code-form";
import {
  ScanResultCard,
  ScannerEmptyState,
  type CouponLookup,
  type ScanPreview,
} from "@/components/scan/scan-result-card";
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

    const timer = window.setTimeout(() => {
      const el = document.getElementById("ateno-qr-reader");
      if (!el || cancelled) return;
      el.innerHTML = "";
      const scanner = new Html5Qrcode("ateno-qr-reader");
      scannerRef.current = scanner;
      scanner
        .start(
          { facingMode: "environment" },
          { fps: 8, qrbox: { width: 240, height: 240 } },
          (decoded) => {
            if (cancelled) return;
            if (decoded === lastScanRef.current) return;
            if (lookupInFlightRef.current) return;
            lastScanRef.current = decoded;
            void lookup(decoded, "computer");
          },
          () => undefined,
        )
        .then(() => {
          if (!cancelled) setCamera({ phase: "active" });
        })
        .catch((e: unknown) => {
          if (cancelled) return;
          const classified = classifyCameraError(e);
          setCamera({
            phase: "error",
            kind: classified.kind,
            title: classified.title,
            description: classified.description,
          });
        });
    }, 0);

    return () => {
      cancelled = true;
      window.clearTimeout(timer);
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

  return (
    <div className="grid h-full min-h-0 gap-3 lg:grid-cols-[minmax(0,1.55fr)_minmax(280px,0.9fr)]">
      <Card className="flex min-h-0 flex-col overflow-hidden border-border bg-card p-3 shadow-sm sm:p-4">
        <div className="mb-3 flex items-center justify-between gap-2">
          <div
            className="grid flex-1 grid-cols-2 gap-1 rounded-lg border border-border bg-muted/40 p-0.5"
            role="tablist"
            aria-label="Источник"
          >
            <button
              type="button"
              role="tab"
              aria-selected={mode === "computer"}
              className={cn(
                "rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors duration-150 sm:text-sm",
                mode === "computer"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground",
              )}
              onClick={() => setMode("computer")}
            >
              Камера
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={mode === "phone"}
              className={cn(
                "rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors duration-150 sm:text-sm",
                mode === "phone"
                  ? "bg-card text-foreground shadow-sm"
                  : "text-muted-foreground hover:text-foreground",
              )}
              onClick={() => setMode("phone")}
            >
              Телефон
            </button>
          </div>
          <Badge
            className={cn(
              "shrink-0 border",
              cameraBadge.tone === "ok" &&
                "border-emerald-500/20 bg-emerald-500/10 text-emerald-700",
              cameraBadge.tone === "warn" &&
                "border-amber-500/20 bg-amber-500/10 text-amber-700",
            )}
          >
            {cameraBadge.label}
          </Badge>
        </div>

        <div className="min-h-0 flex-1 space-y-3 overflow-y-auto">
          {mode === "computer" ? (
            <>
              <CameraViewport
                mode="computer"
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
                  setCameraRetry((value) => value + 1);
                }}
              />
              <ManualCodeForm
                value={manual}
                onChange={setManual}
                pending={searching}
                autoFocus={camera.phase === "error"}
                fieldError={error && !preview ? error : undefined}
                onSubmit={(value) => void lookup(value, "computer")}
              />
            </>
          ) : (
            <div className="space-y-3">
              <div className="flex flex-wrap items-center gap-3 rounded-xl border border-border bg-muted/30 p-3">
                {pairQr ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={pairQr}
                    alt="QR для телефона"
                    className="h-36 w-36 rounded-lg border border-border bg-card"
                  />
                ) : (
                  <div className="flex h-36 w-36 items-center justify-center rounded-lg border border-border bg-card text-xs text-muted-foreground">
                    Готовим…
                  </div>
                )}
                <div className="min-w-0 flex-1 space-y-2 text-xs text-muted-foreground sm:text-sm">
                  <p className="m-0">
                    Откройте QR на телефоне. Результат появится справа.
                  </p>
                  {session ? (
                    <p className="m-0">
                      До {format(new Date(session.expires_at), "HH:mm", { locale: ru })}
                    </p>
                  ) : null}
                  <p className="m-0" aria-live="polite">
                    {phoneStatus}
                  </p>
                  <div className="flex flex-wrap gap-2">
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      className="w-auto"
                      disabled={startPhoneSession.isPending}
                      onClick={() => {
                        setSession(null);
                        setPairQr("");
                        setPreview(null);
                        setActionSuccess(null);
                        setPhoneStatus("Создаём новую ссылку…");
                        startPhoneSession.mutate();
                      }}
                    >
                      Новая ссылка
                    </Button>
                    {pairToken ? (
                      <a
                        className="inline-flex h-9 items-center justify-center rounded-lg border border-border px-3 text-sm font-medium text-foreground no-underline hover:bg-muted"
                        href={`/scan/phone?token=${encodeURIComponent(pairToken)}`}
                        target="_blank"
                        rel="noreferrer"
                      >
                        Открыть
                      </a>
                    ) : null}
                  </div>
                </div>
              </div>
              <ManualCodeForm
                value={manual}
                onChange={setManual}
                pending={searching}
                onSubmit={(value) => void lookup(value, "computer")}
              />
            </div>
          )}

          {error && preview?.kind !== "unresolved" ? <Alert>{error}</Alert> : null}
        </div>
      </Card>

      <Card className="flex min-h-0 flex-col overflow-hidden border-border bg-card p-3 shadow-sm sm:p-4">
        <p className="m-0 mb-3 text-sm font-semibold text-foreground">Результат</p>
        <div className="min-h-0 flex-1 overflow-y-auto">
          {!preview && !searching && !actionSuccess ? (
            <div className="flex h-full min-h-[160px] flex-col items-center justify-center px-3 text-center">
              <ScannerEmptyState phoneMode={mode === "phone"} />
            </div>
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
        </div>
      </Card>
    </div>
  );
}
