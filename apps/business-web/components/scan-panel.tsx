"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import { Html5Qrcode } from "html5-qrcode";
import QRCode from "qrcode";
import { useEffect, useRef, useState } from "react";
import { apiFetch, Booking, Coupon, PortalApiError } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";

type CouponLookup = Coupon & {
  code?: string;
  canRedeem?: boolean;
  claim?: { customer_id: string; status: string } | null;
  redemptionCounts?: { total: number; customer: number };
  customerId?: string;
};

type ScanPreview =
  | { kind: "booking"; booking: Booking; payload: string }
  | { kind: "coupon"; coupon: CouponLookup; payload: string; customerId?: string }
  | { kind: "unresolved"; payload: string; detail: string };

type ScanSession = {
  id: string;
  token: string;
  status: string;
  last_payload?: string | null;
  last_scanned_at?: string | null;
  expires_at: string;
};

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
      if (kind === "booking") return "Бронь с таким кодом не найдена в этом бизнесе";
      if (kind === "coupon") return "Купон с таким кодом не найден в этом бизнесе";
      return "Код не найден";
    }
    return e.message;
  }
  return e instanceof Error ? e.message : "Не удалось распознать код";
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
  const [cameraState, setCameraState] = useState("Запуск камеры…");
  const [session, setSession] = useState<ScanSession | null>(null);
  const [pairQr, setPairQr] = useState("");
  const [phoneStatus, setPhoneStatus] = useState("Ожидаем сканирование с телефона…");
  const scannerRef = useRef<Html5Qrcode | null>(null);
  const lastScanRef = useRef("");
  const lastPhonePayloadRef = useRef("");
  const sessionTokenRef = useRef<string>("");
  const businessIdRef = useRef(businessId);
  businessIdRef.current = businessId;

  async function lookup(raw: string, source: "computer" | "phone" = "computer") {
    const activeBusinessId = businessIdRef.current;
    if (!activeBusinessId || !enabled) return;
    const parsed = parseScanPayload(raw);
    setError("");
    setPreview(null);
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
          detail: "Формат кода не распознан",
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
      // Preserve pairing token — GET always returns it, but keep a ref fallback.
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
    const el = document.getElementById("ateno-qr-reader");
    if (!el) return;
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
          lastScanRef.current = decoded;
          void lookup(decoded, "computer");
        },
        () => undefined,
      )
      .then(() => {
        if (!cancelled) setCameraState("Наведите камеру на QR клиента");
      })
      .catch((e: Error) => {
        if (!cancelled) setCameraState(e.message || "Камера недоступна — введите код вручную");
      });
    return () => {
      cancelled = true;
      scannerRef.current = null;
      void stopScanner(scanner);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [enabled, businessId, mode]);

  const checkIn = useMutation({
    mutationFn: (confirmationCode: string) =>
      apiFetch(`/business/bookings/check-in`, {
        method: "POST",
        body: JSON.stringify({ businessId, confirmationCode }),
      }),
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["business", businessId, "bookings"] });
      setPreview(null);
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
      lastScanRef.current = "";
    },
    onError: (e: Error) => setError(e.message),
  });

  const pairToken = session?.token || sessionTokenRef.current;

  return (
    <div className="scan-layout">
      <section className="panel scan-camera">
        <h2>Сканер QR</h2>
        <div className="segments scan-mode-switch">
          <button
            className={mode === "computer" ? "active" : ""}
            onClick={() => setMode("computer")}
            type="button"
          >
            Компьютер
          </button>
          <button
            className={mode === "phone" ? "active" : ""}
            onClick={() => setMode("phone")}
            type="button"
          >
            Телефон
          </button>
        </div>

        <div
          id="ateno-qr-reader"
          className="scan-viewer"
          hidden={mode !== "computer"}
          style={{ display: mode === "computer" ? undefined : "none" }}
        />

        {mode === "computer" ? (
          <>
            <p className="scan-hint">{cameraState}</p>
            <form
              className="scan-manual"
              onSubmit={(event) => {
                event.preventDefault();
                void lookup(manual, "computer");
              }}
            >
              <input
                className="input"
                value={manual}
                onChange={(e) => setManual(e.target.value)}
                placeholder="Или введите AT-… / код купона"
              />
              <button className="button" type="submit" disabled={!manual.trim()}>
                Найти
              </button>
            </form>
          </>
        ) : (
          <div className="phone-pair">
            <p className="scan-hint">
              Отсканируйте этот QR камерой телефона — откроется страница сканера.
              Результат появится справа на компьютере.
            </p>
            {pairQr ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={pairQr} alt="QR для телефона" className="phone-pair-qr" />
            ) : (
              <div className="empty">Готовим ссылку…</div>
            )}
            {session && (
              <p className="scan-hint">
                Сессия до {format(new Date(session.expires_at), "HH:mm", { locale: ru })}
              </p>
            )}
            <p className={`auth-alert ${preview ? "success" : "info"}`}>{phoneStatus}</p>
            <div className="actions">
              <button
                className="button"
                type="button"
                disabled={startPhoneSession.isPending}
                onClick={() => {
                  setSession(null);
                  setPairQr("");
                  setPreview(null);
                  setPhoneStatus("Создаём новую ссылку…");
                  startPhoneSession.mutate();
                }}
              >
                Новая ссылка
              </button>
              {pairToken && (
                <a
                  className="button"
                  href={`/scan/phone?token=${encodeURIComponent(pairToken)}`}
                  target="_blank"
                  rel="noreferrer"
                >
                  Открыть ссылку
                </a>
              )}
            </div>
          </div>
        )}
        {error && <p className="auth-alert error">{error}</p>}
      </section>
      <section className="panel">
        <h2>Результат</h2>
        {!preview && (
          <div className="empty">
            {mode === "phone"
              ? "Ждём сканирование с телефона…"
              : "Отсканируйте QR гостя или купона"}
          </div>
        )}
        {preview?.kind === "booking" && (
          <div className="scan-result">
            <span className={`badge ${preview.booking.status.toLowerCase()}`}>
              {preview.booking.status}
            </span>
            <h3>{preview.booking.customer_name}</h3>
            <p>
              {format(new Date(preview.booking.starts_at), "d MMM, HH:mm", { locale: ru })} ·{" "}
              {preview.booking.party_size} гост.
            </p>
            <code>{preview.booking.confirmation_code}</code>
            {preview.booking.status === "CONFIRMED" ? (
              <button
                className="button"
                disabled={checkIn.isPending}
                onClick={() => checkIn.mutate(preview.booking.confirmation_code)}
              >
                {checkIn.isPending ? "Отмечаем…" : "Отметить прибытие"}
              </button>
            ) : preview.booking.status === "CHECKED_IN" ? (
              <p>Гость уже отмечен</p>
            ) : (
              <p>Для отметки бронь должна быть подтверждена</p>
            )}
          </div>
        )}
        {preview?.kind === "coupon" && (
          <div className="scan-result">
            <span className="badge">{preview.coupon.status}</span>
            <h3>
              {preview.coupon.title.ru ??
                preview.coupon.title.en ??
                Object.values(preview.coupon.title)[0]}
            </h3>
            <p>{preview.coupon.type.replaceAll("_", " ")}</p>
            <small>
              до {format(new Date(preview.coupon.expires_at), "d MMM yyyy", { locale: ru })}
            </small>
            {preview.customerId && <code>Клиент: {preview.customerId.slice(0, 8)}…</code>}
            {preview.coupon.canRedeem && preview.customerId ? (
              <button
                className="button"
                disabled={redeem.isPending}
                onClick={() =>
                  redeem.mutate({
                    code: preview.payload,
                    couponId: preview.coupon.id,
                    customerId: preview.customerId,
                  })
                }
              >
                {redeem.isPending ? "Гасим…" : "Погасить купон"}
              </button>
            ) : (
              <p>
                {preview.customerId
                  ? "Купон нельзя погасить сейчас"
                  : "Нужен QR из кошелька клиента (с customer id)"}
              </p>
            )}
          </div>
        )}
        {preview?.kind === "unresolved" && (
          <div className="scan-result">
            <span className="badge">Получено</span>
            <h3>Код считан</h3>
            <p>{preview.detail}</p>
            <code className="phone-scan-code">{preview.payload}</code>
            <p className="scan-hint">
              Для полного результата нужен QR реальной брони или купона из приложения гостя.
            </p>
          </div>
        )}
      </section>
    </div>
  );
}
