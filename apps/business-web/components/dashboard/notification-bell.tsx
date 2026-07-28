"use client";

import { useEffect, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Bell, CheckCheck } from "lucide-react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui";
import { apiFetch, type Notification } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { formatRelative } from "@/lib/format-relative";
import { useLocale, useT } from "@/lib/i18n";
import { formatBadgeCount } from "@/lib/nav-config";
import { notificationDestination } from "@/lib/notification-destination";
import { cn } from "@/lib/utils";

function invalidateNotificationQueries(
  qc: ReturnType<typeof useQueryClient>,
  businessId?: string,
) {
  void qc.invalidateQueries({ queryKey: ["business", businessId, "notifications"] });
  void qc.invalidateQueries({
    queryKey: ["business", businessId, "notifications-live"],
  });
  void qc.invalidateQueries({
    queryKey: ["business", businessId, "notification-count"],
  });
  void qc.invalidateQueries({
    queryKey: ["business", businessId, "notification-count-live"],
  });
}

export function NotificationBell({ unreadCount }: { unreadCount: number }) {
  const businessId = useBusiness().activeBusinessId;
  const qc = useQueryClient();
  const router = useRouter();
  const { locale } = useLocale();
  const t = useT();
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement | null>(null);
  const badge = formatBadgeCount(unreadCount);

  const list = useQuery({
    queryKey: ["business", businessId, "notifications", "preview"],
    queryFn: () =>
      apiFetch<Notification[]>(
        `/business/notifications?businessId=${businessId}`,
      ),
    enabled: open && !!businessId,
    refetchInterval: open ? 10000 : false,
  });

  const markRead = useMutation({
    mutationFn: (id: string) =>
      apiFetch(`/notifications/${id}/read`, { method: "POST" }),
    onSuccess: () => invalidateNotificationQueries(qc, businessId),
  });

  const markAll = useMutation({
    mutationFn: () => apiFetch("/notifications/read-all", { method: "POST" }),
    onSuccess: () => invalidateNotificationQueries(qc, businessId),
  });

  useEffect(() => {
    if (!open) return;
    const onDown = (event: MouseEvent) => {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    window.addEventListener("mousedown", onDown);
    window.addEventListener("keydown", onKey);
    return () => {
      window.removeEventListener("mousedown", onDown);
      window.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const items = (list.data ?? []).slice(0, 8);
  const unreadItems = items.filter((item) => !item.read_at);

  async function openItem(notification: Notification) {
    if (!notification.read_at) {
      try {
        await markRead.mutateAsync(notification.id);
      } catch {
        /* navigate anyway */
      }
    }
    setOpen(false);
    router.push(notificationDestination(notification));
  }

  return (
    <div className="relative" ref={rootRef} data-tour="notifications">
      <button
        type="button"
        aria-label={
          badge
            ? `${t("nav.notifications")}, ${badge}`
            : t("nav.notifications")
        }
        aria-expanded={open}
        aria-haspopup="dialog"
        className={cn(
          "relative inline-flex h-9 w-9 items-center justify-center rounded-lg border border-border bg-card text-foreground transition-colors duration-150 hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        )}
        onClick={() => setOpen((value) => !value)}
      >
        <Bell className="h-4 w-4" aria-hidden />
        {badge ? (
          <span className="absolute -right-1 -top-1 min-w-4 rounded-full bg-primary px-1 py-0.5 text-center text-[10px] font-semibold leading-none text-primary-foreground">
            {badge}
          </span>
        ) : null}
      </button>

      {open ? (
        <div
          role="dialog"
          aria-label={t("nav.notifications")}
          className="absolute right-0 top-full z-40 mt-2 w-[min(100vw-2rem,22rem)] overflow-hidden rounded-2xl border border-border bg-card shadow-lg"
        >
          <div className="flex items-center justify-between gap-2 border-b border-border px-3 py-2.5">
            <p className="m-0 text-sm font-semibold text-foreground">
              {t("nav.notifications")}
            </p>
            {unreadItems.length > 0 ? (
              <Button
                type="button"
                variant="ghost"
                size="sm"
                className="h-8 w-auto px-2 text-xs"
                disabled={markAll.isPending}
                onClick={() => markAll.mutate()}
              >
                <CheckCheck className="h-3.5 w-3.5" aria-hidden />
                {t("pages.notifications.readAll")}
              </Button>
            ) : null}
          </div>

          <div className="max-h-80 overflow-y-auto">
            {list.isLoading ? (
              <div className="space-y-2 p-3" aria-hidden>
                <div className="h-12 animate-pulse rounded-xl bg-muted" />
                <div className="h-12 animate-pulse rounded-xl bg-muted" />
              </div>
            ) : null}
            {!list.isLoading && items.length === 0 ? (
              <p className="m-0 px-4 py-8 text-center text-sm text-muted-foreground">
                {t("pages.notifications.empty")}
              </p>
            ) : null}
            {items.map((notification) => {
              const unread = !notification.read_at;
              return (
                <button
                  key={notification.id}
                  type="button"
                  className={cn(
                    "flex w-full flex-col gap-1 border-b border-border px-3 py-3 text-left last:border-0 hover:bg-muted/50",
                    unread && "bg-muted/30",
                  )}
                  onClick={() => void openItem(notification)}
                >
                  <span className="flex items-center gap-2">
                    {unread ? (
                      <span className="h-2 w-2 shrink-0 rounded-full bg-primary" />
                    ) : (
                      <span className="h-2 w-2 shrink-0" />
                    )}
                    <span className="truncate text-sm font-medium text-foreground">
                      {notification.title}
                    </span>
                  </span>
                  <span className="pl-4 text-xs text-muted-foreground line-clamp-2">
                    {notification.body}
                  </span>
                  <span className="pl-4 text-[11px] text-muted-foreground">
                    {formatRelative(notification.created_at, locale)}
                  </span>
                </button>
              );
            })}
          </div>

          <div className="border-t border-border p-2">
            <Button
              type="button"
              variant="outline"
              className="h-9 w-full"
              onClick={() => {
                setOpen(false);
                router.push("/notifications");
              }}
            >
              {t("pages.notifications.all")}
            </Button>
          </div>
        </div>
      ) : null}
    </div>
  );
}
