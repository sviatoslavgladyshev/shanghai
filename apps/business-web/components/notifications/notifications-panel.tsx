"use client";

import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Bell,
  BellOff,
  BellRing,
  CalendarDays,
  CheckCheck,
  MessageSquare,
  Settings2,
} from "lucide-react";
import { useRouter } from "next/navigation";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  ListSkeleton,
  SegmentedControl,
  StatusBadge,
} from "@/components/shared/empty-state";
import { Button, Card } from "@/components/ui";
import { apiFetch, type Notification } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { formatRelative } from "@/lib/format-relative";
import { notificationDestination } from "@/lib/notification-destination";
import { subscribeToWebPush } from "@/lib/web-push";
import { useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type FilterId = "all" | "unread" | "booking" | "message" | "system";

function notificationCategory(notification: Notification): FilterId {
  const type = notification.type.toUpperCase();
  if (type.includes("BOOKING")) return "booking";
  if (type.includes("MESSAGE")) return "message";
  return "system";
}

function notificationIcon(notification: Notification) {
  const category = notificationCategory(notification);
  if (category === "booking") return CalendarDays;
  if (category === "message") return MessageSquare;
  return Bell;
}

function actionLabel(notification: Notification): string {
  const category = notificationCategory(notification);
  if (category === "booking") return "Открыть бронирование";
  if (category === "message") return "Открыть диалог";
  return "Открыть";
}

function PushPermissionBanner() {
  const [permission, setPermission] = useState<NotificationPermission | "unsupported">(
    "default",
  );
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (typeof window === "undefined") return;
    if (!("Notification" in window) || !("PushManager" in window)) {
      setPermission("unsupported");
      return;
    }
    setPermission(Notification.permission);
  }, []);

  if (permission === "granted") return null;

  async function enable() {
    setBusy(true);
    setError("");
    try {
      await subscribeToWebPush();
      setPermission("granted");
    } catch (err) {
      setError(err instanceof Error ? err.message : "Не удалось включить push.");
      if ("Notification" in window) setPermission(Notification.permission);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="rounded-xl border border-border bg-muted/40 p-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
        <div className="flex gap-3">
          <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-card">
            {permission === "denied" || permission === "unsupported" ? (
              <BellOff className="h-4 w-4 text-muted-foreground" aria-hidden />
            ) : (
              <BellRing className="h-4 w-4 text-muted-foreground" aria-hidden />
            )}
          </span>
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">
              {permission === "unsupported"
                ? "Браузер не поддерживает push"
                : permission === "denied"
                  ? "Уведомления заблокированы"
                  : "Разрешить уведомления в браузере"}
            </p>
            <p className="mt-1 text-sm text-muted-foreground">
              {permission === "unsupported"
                ? "Этот браузер не умеет показывать push-уведомления Ateno."
                : permission === "denied"
                  ? "Разрешите уведомления в настройках браузера для этого сайта, затем обновите страницу."
                  : "Получайте уведомления о новых бронированиях и сообщениях, даже когда Ateno открыт в другой вкладке."}
            </p>
            {error ? (
              <p className="mt-2 text-sm text-destructive">{error}</p>
            ) : null}
          </div>
        </div>
        {permission === "default" ? (
          <Button
            type="button"
            className="h-10 w-auto shrink-0"
            disabled={busy}
            onClick={() => void enable()}
          >
            {busy ? "Запрос…" : "Разрешить"}
          </Button>
        ) : null}
      </div>
    </div>
  );
}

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

export function NotificationsPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const businessId = useBusiness().activeBusinessId;
  const qc = useQueryClient();
  const router = useRouter();
  const [filter, setFilter] = useState<FilterId>("all");

  const query = useQuery({
    queryKey: ["business", businessId, "notifications"],
    queryFn: () =>
      apiFetch<Notification[]>(
        `/business/notifications?businessId=${businessId}`,
      ),
    enabled: enabled && !!businessId,
    refetchInterval: enabled && businessId ? 10000 : false,
  });

  const markRead = useMutation({
    mutationFn: (id: string) =>
      apiFetch(`/notifications/${id}/read`, { method: "POST" }),
    onSuccess: () => invalidateNotificationQueries(qc, businessId),
  });

  const markAll = useMutation({
    mutationFn: () =>
      apiFetch("/notifications/read-all", { method: "POST" }),
    onSuccess: () => invalidateNotificationQueries(qc, businessId),
  });

  const items = query.data ?? [];
  const unreadCount = items.filter((item) => !item.read_at).length;

  const filtered = useMemo(() => {
    return items.filter((item) => {
      if (filter === "unread") return !item.read_at;
      if (filter === "all") return true;
      return notificationCategory(item) === filter;
    });
  }, [items, filter]);

  async function openNotification(notification: Notification) {
    if (!notification.read_at) {
      try {
        await markRead.mutateAsync(notification.id);
      } catch {
        /* still navigate */
      }
    }
    router.push(notificationDestination(notification));
  }

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.notifications.title")}
        description={t("pages.notifications.subtitle")}
        actions={
          <>
            {unreadCount > 0 ? (
              <Button
                type="button"
                variant="outline"
                className="h-10 w-auto"
                disabled={markAll.isPending}
                onClick={() => markAll.mutate()}
              >
                <CheckCheck className="h-4 w-4" aria-hidden />
                Отметить все как прочитанные
              </Button>
            ) : null}
            <Button
              type="button"
              variant="ghost"
              size="icon"
              className="h-10 w-10"
              aria-label="Настройки уведомлений"
              title="Настройки уведомлений пока недоступны"
              disabled
            >
              <Settings2 className="h-4 w-4" />
            </Button>
          </>
        }
      />

      <PushPermissionBanner />

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="border-b border-border p-3 sm:p-4">
          <SegmentedControl
            value={filter}
            onChange={setFilter}
            className="w-full overflow-x-auto"
            options={[
              { id: "all", label: "Все" },
              { id: "unread", label: "Непрочитанные" },
              { id: "booking", label: "Бронирования" },
              { id: "message", label: "Сообщения" },
              { id: "system", label: "Система" },
            ]}
          />
        </div>

        {query.isLoading ? <ListSkeleton rows={4} /> : null}

        {query.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                query.error instanceof Error
                  ? query.error.message
                  : "Не удалось загрузить уведомления."
              }
              onRetry={() => void query.refetch()}
            />
          </div>
        ) : null}

        {!query.isLoading && !query.isError && items.length === 0 ? (
          <EmptyState
            icon={Bell}
            title="Уведомлений пока нет"
            description="Здесь появятся события о бронированиях, сообщениях и системе."
          />
        ) : null}

        {!query.isLoading &&
        !query.isError &&
        items.length > 0 &&
        filtered.length === 0 ? (
          <EmptyState
            icon={Bell}
            title="Нет уведомлений в этой категории"
            description="Выберите другой фильтр."
            actionLabel="Показать все"
            onAction={() => setFilter("all")}
          />
        ) : null}

        {!query.isLoading && !query.isError && filtered.length > 0 ? (
          <ul className="divide-y divide-border">
            {filtered.map((notification) => {
              const Icon = notificationIcon(notification);
              const unread = !notification.read_at;
              return (
                <li key={notification.id}>
                  <div
                    className={cn(
                      "flex flex-col gap-3 px-4 py-4 sm:flex-row sm:items-start sm:justify-between",
                      unread && "bg-muted/30",
                    )}
                  >
                    <div className="flex min-w-0 gap-3">
                      <span className="relative mt-0.5 flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-background">
                        <Icon
                          className="h-4 w-4 text-muted-foreground"
                          aria-hidden
                        />
                        {unread ? (
                          <span
                            className="absolute -right-0.5 -top-0.5 h-2.5 w-2.5 rounded-full bg-primary"
                            aria-label="Непрочитано"
                          />
                        ) : null}
                      </span>
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-2">
                          <p className="m-0 text-sm font-semibold text-foreground">
                            {notification.title}
                          </p>
                          {unread ? (
                            <StatusBadge tone="info">Новое</StatusBadge>
                          ) : null}
                        </div>
                        <p className="mt-1 text-sm text-muted-foreground">
                          {notification.body}
                        </p>
                        <p className="mt-1.5 text-xs text-muted-foreground">
                          {formatRelative(notification.created_at, locale)}
                        </p>
                      </div>
                    </div>
                    <div className="flex shrink-0 flex-wrap gap-2 sm:flex-col sm:items-stretch">
                      <Button
                        type="button"
                        className="h-9 w-auto"
                        onClick={() => void openNotification(notification)}
                      >
                        {actionLabel(notification)}
                      </Button>
                      {unread ? (
                        <Button
                          type="button"
                          variant="outline"
                          className="h-9 w-auto"
                          disabled={markRead.isPending}
                          onClick={() => markRead.mutate(notification.id)}
                        >
                          Прочитано
                        </Button>
                      ) : null}
                    </div>
                  </div>
                </li>
              );
            })}
          </ul>
        ) : null}
      </Card>
    </div>
  );
}
