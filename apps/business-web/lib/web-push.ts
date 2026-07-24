import { apiFetch } from "./api";
import { runtimeConfig } from "./runtime-config";

function decodeBase64Url(value: string) {
  const padding = "=".repeat((4 - (value.length % 4)) % 4);
  const base64 = (value + padding).replaceAll("-", "+").replaceAll("_", "/");
  return Uint8Array.from(atob(base64), (character) => character.charCodeAt(0));
}

export async function subscribeToWebPush() {
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) {
    throw new Error("Этот браузер не поддерживает push-уведомления.");
  }
  const publicKey = runtimeConfig().vapidPublicKey;
  if (!publicKey) throw new Error("VAPID public key is not configured");
  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error("Разрешение не предоставлено.");
  const registration = await navigator.serviceWorker.register("/push-sw.js");
  const subscription = await registration.pushManager.subscribe({
    userVisibleOnly: true,
    applicationServerKey: decodeBase64Url(publicKey),
  });
  const json = subscription.toJSON();
  await apiFetch("/web-push/subscribe", {
    method: "POST",
    body: JSON.stringify({
      endpoint: json.endpoint,
      p256dh: json.keys?.p256dh,
      auth: json.keys?.auth,
    }),
  });
}
