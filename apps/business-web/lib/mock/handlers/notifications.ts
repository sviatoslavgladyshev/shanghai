import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleNotifications: MockHandler = ({ method, path, params }) => {
  if (method === "GET" && path.startsWith("/business/notifications/unread-count")) {
    const count = mockState.notifications.filter(
      (n) => !("read_at" in n && n.read_at),
    ).length;
    return { count };
  }
  if (method === "GET" && path.startsWith("/business/notifications")) {
    const unreadOnly = params.get("unread") === "true";
    const rows = unreadOnly
      ? mockState.notifications.filter((n) => !("read_at" in n && n.read_at))
      : mockState.notifications;
    return rows;
  }
  if (method === "POST" && path.match(/^\/notifications\/[^/]+\/read$/)) {
    const id = path.split("/")[2];
    mockState.notifications = mockState.notifications.map((n) =>
      n.id === id ? { ...n, read_at: new Date().toISOString() } : n,
    );
    return { ok: true };
  }
  if (method === "POST" && path === "/notifications/read-all") {
    const now = new Date().toISOString();
    mockState.notifications = mockState.notifications.map((n) =>
      "read_at" in n && n.read_at ? n : { ...n, read_at: now },
    );
    return { data: { read: true } };
  }

  return undefined;
};
