"use client";

import { useEffect, useRef, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { AppSidebar } from "@/components/dashboard/app-sidebar";
import { DashboardHeader } from "@/components/dashboard/dashboard-header";
import { useAuth } from "@/lib/auth-context";
import { useBusiness } from "@/lib/business-context";
import { apiFetch, type Conversation, type Notification } from "@/lib/api";
import { cn } from "@/lib/utils";

export function DashboardShell({ children }: { children: React.ReactNode }) {
  const auth = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const business = useBusiness();
  const id = business.activeBusinessId;
  const [toast, setToast] = useState<Notification | null>(null);
  const [mobileOpen, setMobileOpen] = useState(false);
  const lastUnread = useRef(0);

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(`/sign-in?returnTo=${encodeURIComponent(pathname)}`);
    }
  }, [auth.isLoading, auth.isAuthenticated, router, pathname]);

  useEffect(() => {
    if (auth.isAuthenticated && !business.isLoading) {
      if (business.businesses.length === 0) router.replace("/onboarding/business");
      else if (!business.activeBusinessId) router.replace("/select-business");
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
    void apiFetch("/presence/heartbeat", { method: "POST" }).catch(() => undefined);
    const timer = window.setInterval(() => {
      void apiFetch("/presence/heartbeat", { method: "POST" }).catch(() => undefined);
    }, 45000);
    return () => window.clearInterval(timer);
  }, [auth.isAuthenticated]);

  useEffect(() => {
    const count = unread.data?.count ?? 0;
    if (count > lastUnread.current) {
      const newest = latest.data?.[0];
      if (newest) {
        setToast(newest);
        window.setTimeout(
          () => setToast((current) => (current?.id === newest.id ? null : current)),
          7000,
        );
      }
    }
    lastUnread.current = count;
  }, [unread.data?.count, latest.data]);

  if (auth.isLoading || business.isLoading) {
    return (
      <main className="grid min-h-svh place-items-center text-muted-foreground">
        Загружаем рабочее пространство…
      </main>
    );
  }
  if (!auth.isAuthenticated) return null;
  if (!business.activeBusiness) {
    return (
      <main className="grid min-h-svh place-items-center text-muted-foreground">
        Загружаем доступные бизнесы…
      </main>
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
            "mx-auto w-full max-w-[1440px] min-h-0 flex-1",
            pathname.startsWith("/scan")
              ? "overflow-hidden px-3 py-3 sm:px-5 sm:py-3 lg:px-6"
              : "overflow-y-auto px-4 py-5 sm:px-6 sm:py-6 lg:px-8",
          )}
        >
          {children}
        </main>
      </div>

      {toast && !pathname.startsWith("/scan") ? (
        <div
          role="status"
          aria-live="polite"
          className="fixed bottom-5 right-5 z-40 w-[min(100%-2rem,22rem)] rounded-xl border border-border bg-card p-4 shadow-lg"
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
              Закрыть
            </button>
          </div>
          <button
            type="button"
            className={cn(
              "mt-3 inline-flex h-9 items-center justify-center rounded-lg border border-border px-3 text-sm font-medium text-foreground transition-colors duration-150 hover:bg-muted",
            )}
            onClick={() => {
              setToast(null);
              router.push(
                toast.type.includes("MESSAGE") ? "/messages" : "/notifications",
              );
            }}
          >
            Открыть
          </button>
        </div>
      ) : null}
    </div>
  );
}
