"use client";

import { useEffect, useRef, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { AppSidebar } from "@/components/dashboard/app-sidebar";
import { DashboardHeader } from "@/components/dashboard/dashboard-header";
import { AppBootLoader } from "@/components/loading/app-boot-loader";
import {
  AppShellSkeleton,
  type ShellSkeletonVariant,
} from "@/components/loading/app-shell-skeleton";
import { useAuth } from "@/lib/auth-context";
import { useBusiness } from "@/lib/business-context";
import { apiFetch, type Conversation, type Notification } from "@/lib/api";
import { useT } from "@/lib/i18n";
import { notificationDestination } from "@/lib/notification-destination";
import { cn } from "@/lib/utils";

function skeletonVariantForPath(pathname: string): ShellSkeletonVariant {
  const path = pathname.replace(/\/$/, "") || "/";
  if (path.startsWith("/scan")) return "scanner";
  if (path === "/" || path.startsWith("/overview")) return "overview";
  if (path.startsWith("/messages")) return "generic";
  if (
    path.startsWith("/bookings") ||
    path.startsWith("/calendar") ||
    path.startsWith("/customers") ||
    path.startsWith("/notifications") ||
    path.startsWith("/availability")
  ) {
    return "table";
  }
  if (path.startsWith("/settings") || path.startsWith("/onboarding")) {
    return "form";
  }
  return "generic";
}

export function DashboardShell({ children }: { children: React.ReactNode }) {
  const auth = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const business = useBusiness();
  const t = useT();
  const id = business.activeBusinessId;
  const [toast, setToast] = useState<Notification | null>(null);
  const [mobileOpen, setMobileOpen] = useState(false);
  const toastSeeded = useRef(false);
  const seenToastIds = useRef(new Set<string>());
  const toastBusinessId = useRef<string | undefined>(undefined);

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(`/sign-in?returnTo=${encodeURIComponent(pathname)}`);
    }
  }, [auth.isLoading, auth.isAuthenticated, router, pathname]);

  useEffect(() => {
    if (!auth.isAuthenticated || business.isLoading) return;
    if (business.businesses.length === 0) {
      router.replace("/onboarding/business");
      return;
    }
    if (!business.activeBusinessId) {
      router.replace("/select-business");
    }
  }, [
    auth.isAuthenticated,
    business.isLoading,
    business.businesses.length,
    business.activeBusinessId,
    router,
  ]);

  const identity = useQuery({
    queryKey: ["identity"],
    queryFn: () =>
      apiFetch<{ user: { email: string; displayName: string } }>("/me"),
    enabled: auth.isAuthenticated && !auth.isLoading,
    retry: false,
  });

  const unread = useQuery({
    queryKey: ["business", id, "notification-count-live"],
    queryFn: () =>
      apiFetch<{ count: number }>(
        `/business/notifications/unread-count?businessId=${id}`,
      ),
    enabled: auth.isAuthenticated && !!id,
    refetchInterval: auth.isAuthenticated && id ? 4000 : false,
  });

  const latest = useQuery({
    queryKey: ["business", id, "notifications-live"],
    queryFn: () =>
      apiFetch<Notification[]>(
        `/business/notifications?businessId=${id}&unread=true`,
      ),
    enabled: auth.isAuthenticated && !!id,
    refetchInterval: auth.isAuthenticated && id ? 5000 : false,
  });

  const conversations = useQuery({
    queryKey: ["business", id, "conversations", "badge"],
    queryFn: () =>
      apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`),
    enabled: auth.isAuthenticated && !!id,
    refetchInterval: auth.isAuthenticated && id ? 8000 : false,
  });

  useEffect(() => {
    if (!auth.isAuthenticated) return;
    void apiFetch("/presence/heartbeat", {
      method: "POST",
      body: JSON.stringify({}),
    }).catch(() => undefined);
    const timer = window.setInterval(() => {
      void apiFetch("/presence/heartbeat", {
        method: "POST",
        body: JSON.stringify({}),
      }).catch(() => undefined);
    }, 45000);
    return () => window.clearInterval(timer);
  }, [auth.isAuthenticated]);

  useEffect(() => {
    if (toastBusinessId.current !== id) {
      toastBusinessId.current = id;
      toastSeeded.current = false;
      seenToastIds.current = new Set();
      setToast(null);
    }
  }, [id]);

  useEffect(() => {
    // Only toast newly arrived unread notifications — never history on refresh/nav.
    if (!latest.data || unread.data === undefined) return;

    if (!toastSeeded.current) {
      for (const item of latest.data) seenToastIds.current.add(item.id);
      toastSeeded.current = true;
      return;
    }

    const newest = latest.data.find((item) => !seenToastIds.current.has(item.id));
    if (!newest || newest.read_at) return;

    seenToastIds.current.add(newest.id);

    const destination = notificationDestination(newest);
    const destPath = destination.split("?")[0] ?? destination;
    if (
      pathname.startsWith(destPath) ||
      pathname.startsWith("/notifications") ||
      pathname.startsWith("/scan")
    ) {
      return;
    }

    setToast(newest);
    window.setTimeout(
      () =>
        setToast((current) => (current?.id === newest.id ? null : current)),
      7000,
    );
  }, [latest.data, unread.data, pathname]);

  if (auth.isLoading) {
    return (
      <AppBootLoader
        active
        label={t("shell.checkingSession")}
        onRetry={() => window.location.reload()}
      />
    );
  }

  if (!auth.isAuthenticated) {
    return <AppBootLoader active label={t("shell.redirectingSignIn")} />;
  }

  if (identity.isError) {
    return (
      <AppBootLoader
        active={false}
        error={
          identity.error instanceof Error
            ? identity.error.message
            : t("common.checkConnection")
        }
        onRetry={() => void identity.refetch()}
        onSignOut={() => void auth.signOut()}
      />
    );
  }

  if (business.isLoading || !business.activeBusiness) {
    return (
      <AppShellSkeleton
        variant={skeletonVariantForPath(pathname)}
        message={t("shell.loadingBusiness")}
      />
    );
  }

  const unreadCount = unread.data?.count ?? 0;
  const unreadMessages = (conversations.data ?? []).reduce(
    (sum, row) => sum + Number(row.unread_count ?? 0),
    0,
  );

  return (
    <div className="flex h-svh overflow-hidden bg-muted/20">
      <AppSidebar
        mobileOpen={mobileOpen}
        onMobileOpenChange={setMobileOpen}
        unreadNotifications={unreadCount}
        unreadMessages={unreadMessages}
        userEmail={identity.data?.user.email}
        userName={identity.data?.user.displayName}
      />

      <div className="flex min-h-0 min-w-0 flex-1 flex-col overflow-hidden">
        <DashboardHeader
          pathname={pathname}
          businessName={business.activeBusiness.businessName}
          unreadCount={unreadCount}
          onOpenMobileNav={() => setMobileOpen(true)}
        />
        <main
          className={cn(
            "mx-auto w-full max-w-[1440px] min-h-0 min-w-0 flex-1 overflow-x-hidden",
            pathname.startsWith("/scan") || pathname.startsWith("/messages")
              ? "flex flex-col overflow-hidden px-4 py-4 sm:px-6 lg:px-8"
              : "overflow-y-auto px-4 py-5 pb-[max(1.25rem,env(safe-area-inset-bottom))] sm:px-6 sm:py-6 lg:px-8",
          )}
        >
          {children}
        </main>
      </div>

      {toast && !pathname.startsWith("/scan") ? (
        <div
          role="status"
          aria-live="polite"
          className="fixed bottom-[max(1.25rem,env(safe-area-inset-bottom))] left-4 right-4 z-40 w-auto max-w-[22rem] rounded-xl border border-border bg-card p-4 shadow-lg sm:left-auto sm:right-5 sm:w-[min(100%-2rem,22rem)]"
        >
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0">
              <p className="m-0 text-sm font-semibold text-foreground">{toast.title}</p>
              <p className="mt-1 text-sm text-muted-foreground">{toast.body}</p>
            </div>
            <button
              type="button"
              className="text-xs text-muted-foreground transition-colors hover:text-foreground"
              onClick={() => setToast(null)}
            >
              {t("common.close")}
            </button>
          </div>
          <button
            type="button"
            className={cn(
              "mt-3 inline-flex h-9 items-center justify-center rounded-lg border border-border px-3 text-sm font-medium text-foreground transition-colors duration-150 hover:bg-muted",
            )}
            onClick={() => {
              setToast(null);
              router.push(notificationDestination(toast));
            }}
          >
            {t("common.open")}
          </button>
        </div>
      ) : null}
    </div>
  );
}
