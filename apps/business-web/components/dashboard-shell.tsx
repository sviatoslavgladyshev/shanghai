"use client";

import { useEffect, useRef, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { AppSidebar } from "@/components/dashboard/app-sidebar";
import { DashboardHeader } from "@/components/dashboard/dashboard-header";
import { AppBootLoader } from "@/components/loading/app-boot-loader";
import { useAuth } from "@/lib/auth-context";
import { isNetworkError, isUnrecoverableAuthError } from "@/lib/auth-utils";
import { useBusiness } from "@/lib/business-context";
import { apiFetch, type Conversation, type Notification } from "@/lib/api";
import { needsOwnerPersonName } from "@/lib/display-name";
import { useT } from "@/lib/i18n";
import { notificationDestination } from "@/lib/notification-destination";
import { subscribeToWebPush } from "@/lib/web-push";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui";

export function DashboardShell({ children }: { children: React.ReactNode }) {
  const auth = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const business = useBusiness();
  const t = useT();
  const qc = useQueryClient();
  const id = business.activeBusinessId;
  const [toast, setToast] = useState<Notification | null>(null);
  const [mobileOpen, setMobileOpen] = useState(false);
  const [pushPrompt, setPushPrompt] = useState(false);
  const toastSeeded = useRef(false);
  const seenToastIds = useRef(new Set<string>());
  const toastBusinessId = useRef<string | undefined>(undefined);

  const [online, setOnline] = useState(
    typeof navigator === "undefined" ? true : navigator.onLine,
  );
  const [tabVisible, setTabVisible] = useState(
    typeof document === "undefined"
      ? true
      : document.visibilityState !== "hidden",
  );
  const live = online && tabVisible;

  useEffect(() => {
    function onOnline() {
      setOnline(true);
    }
    function onOffline() {
      setOnline(false);
    }
    function onVisibility() {
      setTabVisible(document.visibilityState !== "hidden");
    }
    window.addEventListener("online", onOnline);
    window.addEventListener("offline", onOffline);
    document.addEventListener("visibilitychange", onVisibility);
    return () => {
      window.removeEventListener("online", onOnline);
      window.removeEventListener("offline", onOffline);
      document.removeEventListener("visibilitychange", onVisibility);
    };
  }, []);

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
      apiFetch<{
        user: {
          email: string;
          displayName: string;
          lastName?: string | null;
          avatarUrl?: string | null;
        };
      }>("/me"),
    enabled: auth.isAuthenticated && !auth.isLoading && live,
    retry: (failureCount, error) => {
      if (failureCount >= 1) return false;
      if (isNetworkError(error) || isUnrecoverableAuthError(error)) return false;
      return true;
    },
    retryDelay: 400,
    placeholderData: (previous) => previous,
  });

  const needsPersonName =
    Boolean(identity.data?.user) &&
    needsOwnerPersonName({
      displayName: identity.data!.user.displayName,
      lastName: identity.data!.user.lastName,
      email: identity.data!.user.email,
    });

  useEffect(() => {
    if (!identity.data?.user || identity.isFetching) return;
    if (!needsPersonName) return;
    // After name, send people without a business into business onboarding —
    // never bounce through /settings or /overview (that flashes the shell).
    const returnTo =
      business.isLoading || business.businesses.length > 0
        ? pathname || "/overview"
        : "/onboarding/business";
    router.replace(
      `/onboarding/name?returnTo=${encodeURIComponent(returnTo)}`,
    );
  }, [
    identity.data,
    identity.isFetching,
    needsPersonName,
    business.isLoading,
    business.businesses.length,
    router,
    pathname,
  ]);

  // Never auto-sign-out on a single failed /me — that kicked users out on refresh
  // during token races. Show the error screen with Retry / Sign in instead.

  const unread = useQuery({
    queryKey: ["business", id, "notification-count-live"],
    queryFn: () =>
      apiFetch<{ count: number }>(
        `/business/notifications/unread-count?businessId=${id}`,
      ),
    enabled: auth.isAuthenticated && !!id && live,
    refetchInterval: auth.isAuthenticated && id && live ? 4000 : false,
  });

  const latest = useQuery({
    queryKey: ["business", id, "notifications-live"],
    queryFn: () =>
      apiFetch<Notification[]>(
        `/business/notifications?businessId=${id}&unread=true`,
      ),
    enabled: auth.isAuthenticated && !!id && live,
    refetchInterval: auth.isAuthenticated && id && live ? 5000 : false,
  });

  const conversations = useQuery({
    queryKey: ["business", id, "conversations", "badge"],
    queryFn: () =>
      apiFetch<Conversation[]>(`/business/conversations?businessId=${id}`),
    enabled: auth.isAuthenticated && !!id && live,
    refetchInterval: auth.isAuthenticated && id && live ? 8000 : false,
  });

  useEffect(() => {
    if (!auth.isAuthenticated || !live) return;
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
  }, [auth.isAuthenticated, live]);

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
    const conversationId =
      typeof newest.data_json?.conversationId === "string"
        ? newest.data_json.conversationId
        : undefined;
    const onOpenThread =
      pathname.startsWith("/messages") &&
      conversationId &&
      (typeof window !== "undefined"
        ? new URLSearchParams(window.location.search).get("conversationId") ===
          conversationId
        : false);
    if (
      onOpenThread ||
      pathname.startsWith("/notifications") ||
      pathname.startsWith("/scan")
    ) {
      return;
    }

    setToast(newest);
    void qc.invalidateQueries({ queryKey: ["business", id, "conversations"] });
    window.setTimeout(
      () =>
        setToast((current) => (current?.id === newest.id ? null : current)),
      7000,
    );
  }, [latest.data, unread.data, pathname, id, qc]);

  useEffect(() => {
    if (!auth.isAuthenticated || !live) return;
    try {
      if (window.localStorage.getItem("ateno.webPushPromptDismissed") === "1") return;
      if (typeof Notification !== "undefined" && Notification.permission === "granted") return;
      setPushPrompt(true);
    } catch {
      // ignore storage failures
    }
  }, [auth.isAuthenticated, live]);

  // Keep the full-page shell skeleton until identity + active business are
  // ready. Do not paint the real dashboard with empty/zero placeholders.
  // Cached identity counts as ready even if a background refetch is failing
  // (e.g. offline) — that used to kick users to a fatal error screen.
  const identityReady = Boolean(identity.data);
  const awaitingGate =
    business.isLoading ||
    !identityReady ||
    needsPersonName ||
    business.businesses.length === 0 ||
    !business.activeBusinessId;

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

  // Only treat identity failure as fatal when we have nothing cached.
  // Offline refetches that fail must keep the last successful identity.
  if (identity.isError && !identity.data) {
    const authFatal =
      isUnrecoverableAuthError(identity.error) &&
      !isNetworkError(identity.error);
    return (
      <AppBootLoader
        active={false}
        error={
          authFatal
            ? "Сессия больше недействительна. Войдите снова."
            : identity.error instanceof Error
              ? identity.error.message
              : t("common.checkConnection")
        }
        retryLabel={authFatal ? "Войти снова" : "Повторить"}
        onRetry={() => {
          if (authFatal) {
            void auth.signOut();
            return;
          }
          void identity.refetch();
        }}
        onSignOut={authFatal ? undefined : () => void auth.signOut()}
      />
    );
  }

  // Onboarding / business pick: never flash the dashboard chrome or skeleton.
  if (awaitingGate) {
    return <AppBootLoader active label={t("shell.loadingBusiness")} />;
  }

  // Never replace the whole shell (sidebar/header/tour) with a skeleton while
  // badge queries load — that remount wiped driver.js mid-tour and reset to step 1.
  const activeBusiness = business.activeBusiness!;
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
        userAvatarUrl={identity.data?.user.avatarUrl}
      />

      <div className="flex min-h-0 min-w-0 flex-1 flex-col overflow-hidden">
        {!online ? (
          <div
            role="status"
            className="border-b border-amber-500/30 bg-amber-500/10 px-4 py-2 text-center text-sm text-amber-950 dark:text-amber-100"
          >
            {t("common.checkConnection")}
          </div>
        ) : null}
        <DashboardHeader
          pathname={pathname}
          businessName={activeBusiness.businessName}
          verificationState={activeBusiness.verificationState}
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

      {pushPrompt && !pathname.startsWith("/scan") ? (
        <div className="fixed bottom-[max(1.25rem,env(safe-area-inset-bottom))] left-4 right-4 z-30 w-auto max-w-[22rem] rounded-xl border border-border bg-card p-4 shadow-lg sm:left-auto sm:right-5 sm:w-[min(100%-2rem,22rem)]">
          <p className="m-0 text-sm font-semibold text-foreground">
            Уведомления о сообщениях
          </p>
          <p className="mt-1 text-sm text-muted-foreground">
            Включите push, чтобы не пропускать новые сообщения от клиентов.
          </p>
          <div className="mt-3 flex flex-wrap gap-2">
            <Button
              type="button"
              className="h-9 w-auto"
              onClick={() => {
                void subscribeToWebPush()
                  .then(() => {
                    window.localStorage.setItem("ateno.webPushPromptDismissed", "1");
                    setPushPrompt(false);
                  })
                  .catch(() => {
                    window.localStorage.setItem("ateno.webPushPromptDismissed", "1");
                    setPushPrompt(false);
                  });
              }}
            >
              Включить
            </Button>
            <Button
              type="button"
              variant="outline"
              className="h-9 w-auto"
              onClick={() => {
                window.localStorage.setItem("ateno.webPushPromptDismissed", "1");
                setPushPrompt(false);
              }}
            >
              Позже
            </Button>
          </div>
        </div>
      ) : null}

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
