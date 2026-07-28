import type { Html5Qrcode } from "html5-qrcode";

/** Safely stop and clear an Html5Qrcode instance, ignoring already-stopped races. */
export async function stopScanner(scanner: Html5Qrcode | null) {
  if (!scanner) return;
  try {
    const state = scanner.getState?.();
    if (
      state === 2 ||
      state === 3 ||
      (scanner as { isScanning?: boolean }).isScanning
    ) {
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
