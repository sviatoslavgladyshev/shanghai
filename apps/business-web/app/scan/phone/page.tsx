"use client";

import { Html5Qrcode } from "html5-qrcode";
import { LockKeyhole } from "lucide-react";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { MobileCameraViewport } from "@/components/scan/phone/mobile-camera-viewport";
import { PhoneScanError } from "@/components/scan/phone/phone-scan-error";
import { PhoneScanSuccess } from "@/components/scan/phone/phone-scan-success";
import { PhoneScannerHeader } from "@/components/scan/phone/phone-scanner-header";
import { PhoneScannerShell } from "@/components/scan/phone/phone-scanner-shell";
import {
  formatScanReference,
  isSupportedScanPayload,
} from "@/components/scan/phone/scan-payload-labels";
import { SessionExpiredState } from "@/components/scan/phone/session-expired-state";
import {
  SessionStatusCard,
  type SessionConnectionState,
} from "@/components/scan/phone/session-status-card";
import { Button, Card } from "@/components/ui";
import {
  classifyCameraError,
  type CameraFailureKind,
} from "@/lib/camera-errors";
import { mockApiFetch } from "@/lib/mock-api";
import { loadRuntimeConfig, type RuntimeConfig } from "@/lib/runtime-config";

type Phase =
  | "booting"
  | "ready"
  | "sending"
  | "success"
  | "camera-error"
  | "send-error"
  | "unsupported"
  | "expired"
  | "finished"
  | "missing-token";

type PublicScanSession = {
  id: string;
  token: string;
  status: string;
  last_payload?: string | null;
  expires_at: string;
  business_name?: string;
};

async function stopScanner(scanner: Html5Qrcode | null) {
  if (!scanner) return;
  try {
    await scanner.stop();
  } catch {
    // already stopped
  }
  try {
    scanner.clear();
  } catch {
    // ignore
  }
}

async function probeScanSession(token: string, config: RuntimeConfig): Promise<PublicScanSession> {
  if (config.authMode === "mock") {
    return mockApiFetch<PublicScanSession>(
      `/scan-sessions/${encodeURIComponent(token)}`,
      undefined,
      config,
    );
  }
  const response = await fetch(
    `${config.apiBaseUrl.replace(/\/$/, "")}/api/v1/scan-sessions/${encodeURIComponent(token)}`,
  );
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new Error(
      body?.error?.message ??
        body?.message ??
        "Ссылка недействительна или истекла. Создайте новую на компьютере.",
    );
  }
  return (body?.data ?? body) as PublicScanSession;
}

async function postScanPayload(
  token: string,
  payload: string,
  config: RuntimeConfig,
): Promise<void> {
  if (config.authMode === "mock") {
    mockApiFetch(
      `/scan-sessions/${encodeURIComponent(token)}/payload`,
      {
        method: "POST",
        body: JSON.stringify({ payload }),
      },
      config,
    );
    return;
  }
  const response = await fetch(
    `${config.apiBaseUrl.replace(/\/$/, "")}/api/v1/scan-sessions/${encodeURIComponent(token)}/payload`,
    {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ payload }),
    },
  );
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new Error(body?.error?.message ?? body?.message ?? `HTTP ${response.status}`);
  }
}

function phoneCameraCopy(kind: CameraFailureKind): { title: string; description: string } {
  switch (kind) {
    case "permission-denied":
      return {
        title: "Нет доступа к камере",
        description: "Разрешите доступ в настройках браузера.",
      };
    case "no-device":
      return {
        title: "Камера не найдена",
        description: "Откройте ссылку на устройстве с камерой.",
      };
    case "device-busy":
      return {
        title: "Камера занята",
        description: "Закройте другое приложение, использующее камеру.",
      };
    default: {
      const classified = { kind } as const;
      void classified;
      return {
        title: "Не удалось запустить камеру",
        description: "Повторите попытку или откройте ссылку на другом устройстве.",
      };
    }
  }
}

function formatExpiryCountdown(expiresAt: string | undefined, nowMs: number): string | undefined {
  if (!expiresAt) return undefined;
  const remaining = new Date(expiresAt).getTime() - nowMs;
  if (!Number.isFinite(remaining) || remaining > 5 * 60_000) return undefined;
  if (remaining <= 0) return "Сессия истекла";
  const totalSec = Math.ceil(remaining / 1000);
  const mins = Math.floor(totalSec / 60);
  const secs = String(totalSec % 60).padStart(2, "0");
  return `Истечёт через ${String(mins).padStart(2, "0")}:${secs}`;
}

function readPhoneSearchParams() {
  if (typeof window === "undefined") {
    return { token: null as string | null, debug: false, state: null as string | null };
  }
  const params = new URLSearchParams(window.location.search);
  return {
    token: params.get("token"),
    debug: params.get("debug") === "1",
    state: params.get("state"),
  };
}

export default function PhoneScanPage() {
  const initialParams = readPhoneSearchParams();
  const [phase, setPhase] = useState<Phase>("booting");
  const [token, setToken] = useState<string | null>(initialParams.token);
  const [debugEnabled, setDebugEnabled] = useState(initialParams.debug);
  const [isDevPreview, setIsDevPreview] = useState(false);
  const [uiPreviewState, setUiPreviewState] = useState<string | null>(
    initialParams.state ?? (initialParams.token === "preview-phone" ? "success" : null),
  );
  const [scanKey, setScanKey] = useState(0);
  const [lastCode, setLastCode] = useState("");
  const [pendingRetryCode, setPendingRetryCode] = useState("");
  const [businessName, setBusinessName] = useState<string | undefined>();
  const [expiresAt, setExpiresAt] = useState<string | undefined>();
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [connection, setConnection] = useState<SessionConnectionState>("connected");
  const [cameraFailure, setCameraFailure] = useState<{
    kind: CameraFailureKind;
    title: string;
    description: string;
  } | null>(null);

  const lastSent = useRef("");
  const phaseRef = useRef<Phase>("booting");
  const scannerRef = useRef<Html5Qrcode | null>(null);
  const configRef = useRef<RuntimeConfig | null>(null);
  const successFocusRef = useRef<HTMLDivElement | null>(null);

  const updatePhase = useCallback((next: Phase) => {
    phaseRef.current = next;
    setPhase(next);
  }, []);

  useEffect(() => {
    const params = readPhoneSearchParams();
    setToken(params.token);
    setDebugEnabled(params.debug);
    // preview-phone defaults to success UI unless explicitly ?state=scan
    if (params.state) {
      setUiPreviewState(params.state);
    } else if (params.token === "preview-phone") {
      setUiPreviewState("success");
    } else {
      setUiPreviewState(null);
    }
  }, []);

  useEffect(() => {
    if (!expiresAt) return;
    const id = window.setInterval(() => setNowMs(Date.now()), 1000);
    return () => window.clearInterval(id);
  }, [expiresAt]);

  useEffect(() => {
    if (!expiresAt) return;
    if (new Date(expiresAt).getTime() > Date.now()) return;
    void stopScanner(scannerRef.current);
    scannerRef.current = null;
    updatePhase("expired");
    setConnection("expired");
  }, [expiresAt, nowMs, updatePhase]);

  const stopCamera = useCallback(async () => {
    const active = scannerRef.current;
    scannerRef.current = null;
    await stopScanner(active);
  }, []);

  const finishSession = useCallback(async () => {
    await stopCamera();
    lastSent.current = "";
    setLastCode("");
    setPendingRetryCode("");
    updatePhase("finished");
  }, [stopCamera, updatePhase]);

  const resetForNextScan = useCallback(async () => {
    await stopCamera();
    lastSent.current = "";
    setLastCode("");
    setPendingRetryCode("");
    setCameraFailure(null);
    setConnection("connected");
    // Leave success preview mode so "Сканировать следующий" opens the camera.
    setUiPreviewState("scan");
    if (typeof window !== "undefined") {
      const url = new URL(window.location.href);
      url.searchParams.set("state", "scan");
      window.history.replaceState({}, "", url.toString());
    }
    updatePhase("booting");
    setScanKey((value) => value + 1);
  }, [stopCamera, updatePhase]);

  const sendPayload = useCallback(
    async (decoded: string) => {
      if (!token || !configRef.current) return;
      if (decoded === lastSent.current) return;
      if (phaseRef.current === "success" || phaseRef.current === "sending") return;

      if (!isSupportedScanPayload(decoded)) {
        lastSent.current = decoded;
        setLastCode(decoded);
        await stopCamera();
        updatePhase("unsupported");
        return;
      }

      lastSent.current = decoded;
      setLastCode(decoded);
      setPendingRetryCode(decoded);
      updatePhase("sending");

      try {
        await postScanPayload(token, decoded, configRef.current);
        await stopCamera();
        setConnection("connected");
        updatePhase("success");
        window.setTimeout(() => successFocusRef.current?.focus(), 50);
      } catch {
        await stopCamera();
        setConnection("disconnected");
        updatePhase("send-error");
        lastSent.current = "";
      }
    },
    [stopCamera, token, updatePhase],
  );

  useEffect(() => {
    if (!token) {
      updatePhase("missing-token");
      return;
    }
    let cancelled = false;

    async function start() {
      updatePhase("booting");
      setCameraFailure(null);
      setConnection("connected");
      try {
        const config = await loadRuntimeConfig();
        configRef.current = config;
        setIsDevPreview(config.environment === "dev_preview");

        // UI-only preview: jump straight to a finished success state.
        // Use ?state=scan to force the live camera UI.
        const wantsSuccessPreview =
          config.environment === "dev_preview" &&
          config.authMode === "mock" &&
          uiPreviewState !== "scan" &&
          (uiPreviewState === "success" || token === "preview-phone");

        if (wantsSuccessPreview) {
          const session = await probeScanSession(token!, config).catch(() => null);
          if (cancelled) return;
          setBusinessName(session?.business_name ?? "Чайный дом Юйюань");
          setExpiresAt(session?.expires_at);
          setLastCode("ateno:booking:AT-DEMO001");
          updatePhase("success");
          return;
        }

        const session = await probeScanSession(token!, config);
        if (session.status !== "OPEN") {
          updatePhase("expired");
          setConnection("expired");
          return;
        }
        if (cancelled) return;

        setBusinessName(session.business_name);
        setExpiresAt(session.expires_at);

        await stopScanner(scannerRef.current);
        scannerRef.current = null;
        const mount = document.getElementById("phone-qr-reader");
        if (mount) mount.innerHTML = "";

        const scanner = new Html5Qrcode("phone-qr-reader");
        scannerRef.current = scanner;
        await scanner.start(
          { facingMode: "environment" },
          { fps: 8, qrbox: { width: 240, height: 240 } },
          (decoded) => {
            if (cancelled) return;
            void sendPayload(decoded);
          },
          () => undefined,
        );
        if (!cancelled) {
          updatePhase("ready");
        }
      } catch (e) {
        if (cancelled) return;
        const message = e instanceof Error ? e.message : String(e ?? "");
        if (/истек|истёк|недействительн|закрыт|expired|invalid/i.test(message)) {
          updatePhase("expired");
          setConnection("expired");
          return;
        }
        const classified = classifyCameraError(e);
        const copy = phoneCameraCopy(classified.kind);
        setCameraFailure({
          kind: classified.kind,
          title: copy.title,
          description: copy.description,
        });
        updatePhase("camera-error");
      }
    }

    void start();
    return () => {
      cancelled = true;
      const active = scannerRef.current;
      scannerRef.current = null;
      void stopScanner(active);
    };
  }, [token, scanKey, updatePhase, sendPayload, uiPreviewState]);

  useEffect(() => {
    function onVisibility() {
      if (document.visibilityState === "hidden" && phaseRef.current === "ready") {
        // Keep session alive; tracks stay for resume. Cleanup happens on unmount/exit.
      }
    }
    document.addEventListener("visibilitychange", onVisibility);
    return () => document.removeEventListener("visibilitychange", onVisibility);
  }, []);

  const expiresLabel = useMemo(
    () => formatExpiryCountdown(expiresAt, nowMs),
    [expiresAt, nowMs],
  );

  const referenceLabel = useMemo(
    () => (lastCode ? formatScanReference(lastCode) : undefined),
    [lastCode],
  );

  const showCamera =
    phase === "booting" ||
    phase === "ready" ||
    phase === "sending" ||
    phase === "camera-error";

  const viewportStatusLabel =
    phase === "sending"
      ? "Отправляем…"
      : phase === "booting"
        ? "Подключаем…"
        : "Ищем QR-код";

  const footer = (
    <div className="space-y-3">
      <div className="flex items-start gap-2 px-0.5 text-xs text-muted-foreground">
        <LockKeyhole className="mt-0.5 h-3.5 w-3.5 shrink-0" aria-hidden />
        <p className="m-0">Коды передаются только в текущую сессию Ateno.</p>
      </div>
      <p className="m-0 text-center text-[11px] text-muted-foreground">
        Ateno Business · Защищённая сессия
      </p>
    </div>
  );

  if (phase === "missing-token") {
    return (
      <PhoneScannerShell footer={footer}>
        <PhoneScannerHeader />
        <Card className="rounded-2xl border-border bg-card p-5 shadow-sm">
          <h2 className="m-0 text-lg font-semibold text-foreground">Нужна ссылка с компьютера</h2>
          <p className="mt-1.5 m-0 text-sm text-muted-foreground">
            Откройте эту страницу по QR из раздела «Сканер» → «Телефон».
          </p>
        </Card>
      </PhoneScannerShell>
    );
  }

  if (phase === "finished") {
    return (
      <PhoneScannerShell footer={footer}>
        <PhoneScannerHeader />
        <Card className="rounded-2xl border-border bg-card p-5 text-center shadow-sm" role="status">
          <h2 className="m-0 text-lg font-semibold text-foreground">Сессия завершена</h2>
          <p className="mt-1.5 m-0 text-sm text-muted-foreground">
            Можно закрыть эту вкладку.
          </p>
        </Card>
      </PhoneScannerShell>
    );
  }

  if (phase === "expired") {
    return (
      <PhoneScannerShell footer={footer}>
        <PhoneScannerHeader onClose={() => void finishSession()} />
        <SessionStatusCard state="expired" onClose={() => void finishSession()} />
        <SessionExpiredState onClose={() => void finishSession()} />
      </PhoneScannerShell>
    );
  }

  return (
    <PhoneScannerShell footer={footer}>
      <PhoneScannerHeader onClose={() => void finishSession()} />

      <SessionStatusCard
        state={connection}
        businessName={businessName}
        expiresLabel={expiresLabel}
        onReconnect={() => void resetForNextScan()}
      />

      {showCamera ? (
        <MobileCameraViewport
          status={
            phase === "camera-error"
              ? "error"
              : phase === "sending"
                ? "sending"
                : phase === "ready"
                  ? "ready"
                  : "booting"
          }
          statusLabel={viewportStatusLabel}
          statusBusy={phase === "sending" || phase === "booting"}
          dimmed={phase === "sending"}
          failure={cameraFailure ?? undefined}
          onRetry={() => void resetForNextScan()}
        />
      ) : null}

      {phase === "success" ? (
        <div ref={successFocusRef} tabIndex={-1} className="outline-none">
          <PhoneScanSuccess
            referenceLabel={referenceLabel}
            onScanNext={() => void resetForNextScan()}
            onFinish={() => void finishSession()}
          />
        </div>
      ) : null}

      {phase === "send-error" ? (
        <PhoneScanError
          kind="transmission"
          title="Не удалось отправить код"
          description="Проверьте соединение и повторите попытку."
          onRetry={() => {
            if (pendingRetryCode) void sendPayload(pendingRetryCode);
          }}
          onRescan={() => void resetForNextScan()}
        />
      ) : null}

      {phase === "unsupported" ? (
        <PhoneScanError
          kind="unsupported"
          title="Код не поддерживается"
          description="Отсканируйте QR-код бронирования или купона Ateno."
          onRescan={() => void resetForNextScan()}
        />
      ) : null}

      {debugEnabled &&
      isDevPreview &&
      (phase === "ready" || phase === "camera-error") ? (
        <Button
          type="button"
          variant="outline"
          className="h-10 rounded-xl text-xs text-muted-foreground"
          onClick={() => void sendPayload("ateno:booking:AT-DEMO001")}
        >
          Debug: send demo booking
        </Button>
      ) : null}
    </PhoneScannerShell>
  );
}
