"use client";

import { Html5Qrcode } from "html5-qrcode";
import { useCallback, useEffect, useRef, useState } from "react";
import { loadRuntimeConfig } from "@/lib/runtime-config";

type Phase = "booting" | "ready" | "sending" | "success" | "error";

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

export default function PhoneScanPage() {
  const [phase, setPhase] = useState<Phase>("booting");
  const [status, setStatus] = useState("Открываем камеру…");
  const [lastCode, setLastCode] = useState("");
  const [error, setError] = useState("");
  const [token, setToken] = useState<string | null>(null);
  const [scanKey, setScanKey] = useState(0);
  const lastSent = useRef("");
  const phaseRef = useRef<Phase>("booting");
  const scannerRef = useRef<Html5Qrcode | null>(null);
  const apiBaseRef = useRef("");

  const updatePhase = useCallback((next: Phase) => {
    phaseRef.current = next;
    setPhase(next);
  }, []);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    setToken(params.get("token"));
  }, []);

  const resetForNextScan = useCallback(() => {
    lastSent.current = "";
    setLastCode("");
    setError("");
    updatePhase("booting");
    setStatus("Готовим камеру…");
    setScanKey((value) => value + 1);
  }, [updatePhase]);

  useEffect(() => {
    if (!token) return;
    let cancelled = false;

    async function start() {
      updatePhase("booting");
      setStatus("Проверяем ссылку…");
      setError("");
      try {
        const config = await loadRuntimeConfig();
        apiBaseRef.current = config.apiBaseUrl.replace(/\/$/, "");
        const probe = await fetch(
          `${apiBaseRef.current}/api/v1/scan-sessions/${encodeURIComponent(token!)}`,
        );
        const probeBody = await probe.json().catch(() => ({}));
        if (!probe.ok) {
          throw new Error(
            probeBody?.error?.message ??
              probeBody?.message ??
              "Ссылка недействительна или истекла. Создайте новую на компьютере.",
          );
        }
        if (probeBody?.data?.status !== "OPEN") {
          throw new Error("Сессия закрыта. Создайте новую ссылку на компьютере.");
        }
        if (cancelled) return;

        await stopScanner(scannerRef.current);
        scannerRef.current = null;
        const mount = document.getElementById("phone-qr-reader");
        if (mount) mount.innerHTML = "";

        const scanner = new Html5Qrcode("phone-qr-reader");
        scannerRef.current = scanner;
        await scanner.start(
          { facingMode: "environment" },
          { fps: 8, qrbox: { width: 260, height: 260 } },
          async (decoded) => {
            if (cancelled || decoded === lastSent.current) return;
            if (phaseRef.current === "success" || phaseRef.current === "sending") return;
            lastSent.current = decoded;
            setLastCode(decoded);
            updatePhase("sending");
            setStatus("Отправляем на компьютер…");
            setError("");
            try {
              const response = await fetch(
                `${apiBaseRef.current}/api/v1/scan-sessions/${encodeURIComponent(token!)}/payload`,
                {
                  method: "POST",
                  headers: { "content-type": "application/json" },
                  body: JSON.stringify({ payload: decoded }),
                },
              );
              const body = await response.json().catch(() => ({}));
              if (!response.ok) {
                throw new Error(
                  body?.error?.message ?? body?.message ?? `HTTP ${response.status}`,
                );
              }
              if (cancelled) return;
              updatePhase("success");
              setStatus("Готово — код на компьютере");
            } catch (e) {
              if (cancelled) return;
              setError(e instanceof Error ? e.message : "Не удалось отправить код");
              updatePhase("error");
              setStatus("Ошибка отправки");
              lastSent.current = "";
            }
          },
          () => undefined,
        );
        if (!cancelled) {
          updatePhase("ready");
          setStatus("Наведите камеру на QR гостя");
        }
      } catch (e) {
        if (!cancelled) {
          setError(e instanceof Error ? e.message : "Камера недоступна");
          updatePhase("error");
          setStatus("Не удалось запустить сканер");
        }
      }
    }

    void start();
    return () => {
      cancelled = true;
      const active = scannerRef.current;
      scannerRef.current = null;
      void stopScanner(active);
    };
  }, [token, scanKey, updatePhase]);

  if (!token) {
    return (
      <main className="phone-scan">
        <h1>Сканер телефона</h1>
        <p>Откройте эту страницу по QR с компьютера (кнопка «Телефон» в разделе Сканер).</p>
      </main>
    );
  }

  return (
    <main className="phone-scan">
      <h1>Сканер Ateno</h1>

      {phase === "success" && (
        <div className="phone-scan-success" role="status">
          <div className="phone-scan-success-mark" aria-hidden>
            ✓
          </div>
          <h2>Готово</h2>
          <p>Код отправлен на компьютер. Проверьте блок «Результат».</p>
          {lastCode && <code className="phone-scan-code">{lastCode}</code>}
          <button className="button phone-scan-again" type="button" onClick={resetForNextScan}>
            Сканировать ещё
          </button>
        </div>
      )}

      <p
        className={`phone-scan-status phase-${phase}`}
        hidden={phase === "success"}
      >
        {status}
      </p>
      <div
        id="phone-qr-reader"
        className="scan-viewer phone-scan-viewer"
        hidden={phase === "success"}
        style={{ display: phase === "success" ? "none" : undefined }}
      />
      {lastCode && phase !== "ready" && phase !== "success" && (
        <code className="phone-scan-code">{lastCode}</code>
      )}
      {error && <p className="auth-alert error">{error}</p>}
      {phase === "error" && (
        <button className="button phone-scan-again" type="button" onClick={resetForNextScan}>
          Попробовать снова
        </button>
      )}
    </main>
  );
}
