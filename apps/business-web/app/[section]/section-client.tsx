"use client";

import { useQuery } from "@tanstack/react-query";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import { useParams, useRouter } from "next/navigation";
import {
  Bell,
  CalendarRange,
  MessageCircle,
} from "lucide-react";
import { useEffect, useMemo } from "react";
import { useAuth } from "@/lib/auth-context";
import { AttentionPanel } from "@/components/dashboard/attention-panel";
import { MetricCard } from "@/components/dashboard/metric-card";
import { UpcomingBookings } from "@/components/dashboard/upcoming-bookings";
import {
  apiFetch,
  Booking,
  Conversation,
} from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { PAGE_TITLES, canAccessSection } from "@/lib/nav-config";
import { VerificationBadge } from "@/components/shared/verification-badge";
import { ScanPanel } from "@/components/scan/scan-panel";
import { CatalogPanel } from "@/components/catalog/catalog-panel";
import { AnalyticsPanel } from "@/components/analytics/analytics-panel";
import { BookingsPanel } from "@/components/bookings/bookings-panel";
import { AvailabilityPanel } from "@/components/availability/availability-panel";
import { CustomersPanel } from "@/components/customers/customers-panel";
import { MessagesPanel } from "@/components/messages/messages-panel";
import { NotificationsPanel } from "@/components/notifications/notifications-panel";
import { ServicesPanel } from "@/components/services/services-panel";
import { LocationsPanel } from "@/components/locations/locations-panel";
import { CouponsPanel } from "@/components/coupons/coupons-panel";
import { PostsPanel } from "@/components/posts/posts-panel";
import { StaffPanel } from "@/components/staff/staff-panel";
import { SettingsPanel } from "@/components/settings/settings-panel";
import { SetupChecklistCard } from "@/components/onboarding/setup-checklist";
import { RouteContentSkeleton } from "@/components/loading/app-shell-skeleton";
import { ErrorState } from "@/components/shared/empty-state";

const REDESIGNED = new Set([
  "overview",
  "scan",
  "bookings",
  "calendar",
  "messages",
  "notifications",
  "customers",
  "availability",
  "services",
  "locations",
  "coupons",
  "posts",
  "catalog",
  "staff",
  "settings",
  "analytics",
]);

export function SectionClient({ section: sectionProp }: { section?: string }) {
  const params = useParams();
  const router = useRouter();
  const section = sectionProp ?? String(params.section);
  const auth = useAuth();
  const business = useBusiness();
  const authenticated = auth.isAuthenticated && !auth.isLoading;
  const allowed =
    business.isLoading || canAccessSection(section, business.permissions);

  useEffect(() => {
    if (business.isLoading || allowed) return;
    router.replace("/overview");
  }, [allowed, business.isLoading, router]);

  if (!business.isLoading && !allowed) {
    return (
      <ErrorState
        message="У вашей роли нет доступа к этому разделу."
        onRetry={() => router.replace("/overview")}
      />
    );
  }

  return (
    <>
      {!REDESIGNED.has(section) ? (
        <div className="mb-5">
          <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground sm:text-3xl">
            {PAGE_TITLES[section] ?? section}
          </h1>
        </div>
      ) : null}
      {section === "overview" && <Overview enabled={authenticated} />}
      {(section === "bookings" || section === "calendar") && (
        <BookingsPanel
          enabled={authenticated}
          initialView={section === "calendar" ? "week" : "list"}
        />
      )}
      {section === "scan" && <ScanPanel enabled={authenticated} />}
      {section === "catalog" && <CatalogPanel enabled={authenticated} />}
      {section === "messages" && <MessagesPanel enabled={authenticated} />}
      {section === "coupons" && <CouponsPanel enabled={authenticated} />}
      {section === "posts" && <PostsPanel enabled={authenticated} />}
      {section === "notifications" && (
        <NotificationsPanel enabled={authenticated} />
      )}
      {section === "customers" && <CustomersPanel enabled={authenticated} />}
      {section === "availability" && (
        <AvailabilityPanel enabled={authenticated} />
      )}
      {section === "services" && <ServicesPanel enabled={authenticated} />}
      {section === "locations" && <LocationsPanel enabled={authenticated} />}
      {section === "staff" && <StaffPanel enabled={authenticated} />}
      {section === "analytics" && <AnalyticsPanel enabled={authenticated} />}
      {section === "settings" && <SettingsPanel enabled={authenticated} />}
    </>
  );
}

function Overview({ enabled }: { enabled: boolean }) {
  const business = useBusiness();
  const id = business.activeBusinessId;
  const bookings = useQuery({
    queryKey: ["business", id, "bookings"],
    queryFn: () => apiFetch<Booking[]>(`/business/bookings?businessId=${id}`),
    enabled: enabled && !!id,
  });
  const conversations = useQuery({
    queryKey: ["business", id, "conversations"],
    queryFn: () =>
      apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`),
    enabled: enabled && !!id,
  });
  const notifications = useQuery({
    queryKey: ["business", id, "notification-count"],
    queryFn: () =>
      apiFetch<{ count: number }>(
        `/business/notifications/unread-count?businessId=${id}`,
      ),
    enabled: enabled && !!id,
  });

  const items = bookings.data ?? [];
  const today = new Date().toDateString();
  const todayCount = items.filter(
    (x) => new Date(x.starts_at).toDateString() === today,
  ).length;
  const pendingCount = items.filter((x) => x.status === "PENDING").length;
  const unreadMessages = (conversations.data ?? []).reduce(
    (n, x) => n + Number(x.unread_count),
    0,
  );
  const unreadNotifications = notifications.data?.count ?? 0;

  const attention = useMemo(() => {
    const rows = [];
    if (pendingCount > 0) {
      rows.push({
        id: "pending-bookings",
        title: `${pendingCount} бронирований ждут подтверждения`,
        description: "Требуют действия",
        href: "/bookings",
      });
    }
    if (unreadMessages > 0) {
      rows.push({
        id: "unread-messages",
        title: `${unreadMessages} непрочитанных сообщений`,
        description: "Открыть сообщения",
        href: "/messages",
      });
    }
    if (unreadNotifications > 0) {
      rows.push({
        id: "unread-notifications",
        title: `${unreadNotifications} новых уведомлений`,
        description: "За последние обновления",
        href: "/notifications",
      });
    }
    return rows;
  }, [pendingCount, unreadMessages, unreadNotifications]);

  const upcoming = items
    .filter((x) => {
      const status = x.status.toUpperCase();
      return (
        status === "PENDING" ||
        status === "CONFIRMED" ||
        status === "CHECKED_IN"
      );
    })
    .slice()
    .sort(
      (a, b) =>
        new Date(a.starts_at).getTime() - new Date(b.starts_at).getTime(),
    )
    .slice(0, 6);

  const todayLabel = format(new Date(), "d MMMM yyyy", { locale: ru });

  const overviewLoading =
    bookings.isLoading || conversations.isLoading || notifications.isLoading;
  const overviewFailed =
    bookings.isError || conversations.isError || notifications.isError;

  if (overviewLoading) {
    return <RouteContentSkeleton variant="overview" />;
  }

  if (overviewFailed && !bookings.data && !conversations.data) {
    return (
      <ErrorState
        message={
          bookings.error instanceof Error
            ? bookings.error.message
            : conversations.error instanceof Error
              ? conversations.error.message
              : "Не удалось загрузить данные."
        }
        onRetry={() => {
          void bookings.refetch();
          void conversations.refetch();
          void notifications.refetch();
        }}
      />
    );
  }

  return (
    <div className="space-y-5">
      <SetupChecklistCard enabled={enabled} />
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div className="flex min-w-0 flex-wrap items-center gap-2">
          <p className="m-0 text-sm text-muted-foreground sm:text-base">
            Сводка по вашему бизнесу на сегодня.
          </p>
          <VerificationBadge
            state={business.activeBusiness?.verificationState}
            variant="text"
            withPrefix
          />
        </div>
        <p className="text-sm text-muted-foreground">{todayLabel}</p>
      </div>

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <MetricCard
          label="Бронирования сегодня"
          value={todayCount}
          icon={CalendarRange}
          hint="На сегодня"
          href="/bookings"
        />
        <MetricCard
          label="Ожидают подтверждения"
          value={pendingCount}
          icon={CalendarRange}
          hint="Требуют действия"
          href="/bookings"
        />
        <MetricCard
          label="Непрочитанные сообщения"
          value={unreadMessages}
          icon={MessageCircle}
          hint="Открыть сообщения"
          href="/messages"
        />
        <MetricCard
          label="Новые уведомления"
          value={unreadNotifications}
          icon={Bell}
          hint="За последние 24 часа"
          href="/notifications"
        />
      </div>

      <AttentionPanel items={attention} />
      <UpcomingBookings items={upcoming} enabled={enabled} />
    </div>
  );
}
