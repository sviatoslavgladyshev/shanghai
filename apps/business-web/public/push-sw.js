self.addEventListener("push", (event) => {
  const payload = event.data ? event.data.json() : {};
  event.waitUntil(self.registration.showNotification(payload.title || "Ateno Business", {
    body: payload.body || "Новое уведомление",
    icon: "/icon-192.png",
    badge: "/icon-192.png",
    data: payload.data || {},
    tag: payload.data?.notificationId || "ateno-business",
  }));
});
self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const data = event.notification.data || {};
  const conversationId = data.conversationId;
  const destination =
    data.deepLink ||
    (conversationId ? `/messages?conversationId=${conversationId}` : "/notifications");
  event.waitUntil(clients.matchAll({ type: "window", includeUncontrolled: true }).then((windows) => {
    const open = windows.find((item) => "focus" in item);
    if (open) { open.navigate(destination); return open.focus(); }
    return clients.openWindow(destination);
  }));
});
