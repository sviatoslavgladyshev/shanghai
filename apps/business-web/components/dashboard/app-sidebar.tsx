"use client";

import Link from "next/link";
import { useEffect, useMemo, useState } from "react";
import { usePathname } from "next/navigation";
import { PanelLeftClose, PanelLeftOpen, QrCode, Sparkles, X } from "lucide-react";
import { Button } from "@/components/ui";
import { AccountMenu } from "@/components/workspace/account-menu";
import { SidebarBusinessSwitcher } from "@/components/dashboard/sidebar-business-switcher";
import { SidebarNavGroup } from "@/components/dashboard/sidebar-nav-group";
import {
  NAV_GROUPS,
  canAccessNavItem,
  findActiveGroupId,
} from "@/lib/nav-config";
import { useBusiness } from "@/lib/business-context";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import { Tooltip } from "@/components/ui/collapsible";

const COLLAPSED_KEY = "ateno.sidebarCollapsed";
const GROUPS_KEY = "ateno.sidebarGroups";

type AppSidebarProps = {
  mobileOpen: boolean;
  onMobileOpenChange: (open: boolean) => void;
  unreadNotifications: number;
  unreadMessages: number;
  userEmail?: string;
  userName?: string;
  userAvatarUrl?: string | null;
};

export function AppSidebar({
  mobileOpen,
  onMobileOpenChange,
  unreadNotifications,
  unreadMessages,
  userEmail,
  userName,
  userAvatarUrl,
}: AppSidebarProps) {
  const pathname = usePathname();
  const business = useBusiness();
  const t = useT();
  const activeGroupId = findActiveGroupId(pathname);
  const [collapsed, setCollapsed] = useState(false);
  const [expanded, setExpanded] = useState<Record<string, boolean>>({});

  useEffect(() => {
    try {
      setCollapsed(localStorage.getItem(COLLAPSED_KEY) === "1");
      const raw = localStorage.getItem(GROUPS_KEY);
      if (raw) setExpanded(JSON.parse(raw) as Record<string, boolean>);
    } catch {
      // ignore
    }
  }, []);

  useEffect(() => {
    if (!activeGroupId) return;
    setExpanded((current) => {
      if (current[activeGroupId]) return current;
      const next = { ...current, [activeGroupId]: true };
      try {
        localStorage.setItem(GROUPS_KEY, JSON.stringify(next));
      } catch {
        // ignore
      }
      return next;
    });
  }, [activeGroupId]);

  const groups = useMemo(
    () =>
      NAV_GROUPS.map((group) => ({
        ...group,
        label: t(group.labelKey),
        items: group.items
          .filter((item) => canAccessNavItem(item, business.permissions))
          .map((item) => ({ ...item, label: t(item.labelKey) })),
      })).filter((group) => group.items.length > 0),
    [business.permissions, t],
  );

  function toggleCollapsed() {
    setCollapsed((value) => {
      const next = !value;
      try {
        localStorage.setItem(COLLAPSED_KEY, next ? "1" : "0");
      } catch {
        // ignore
      }
      return next;
    });
  }

  function setGroupOpen(id: string, open: boolean) {
    setExpanded((current) => {
      const next = { ...current, [id]: open };
      try {
        localStorage.setItem(GROUPS_KEY, JSON.stringify(next));
      } catch {
        // ignore
      }
      return next;
    });
  }

  const sidebarBody = (
    <aside
      className={cn(
        "flex h-full flex-col border-r border-border bg-card text-foreground",
        collapsed ? "w-[72px]" : "w-[268px]",
      )}
    >
      <div className={cn("shrink-0 border-b border-border", collapsed ? "p-2" : "p-4")}>
        <div
          className={cn(
            "mb-3 flex items-center gap-2",
            collapsed ? "flex-col items-center" : "justify-between",
          )}
        >
          <Link
            href="/overview"
            className={cn(
              "inline-flex items-center gap-2.5 text-foreground no-underline",
              collapsed && "justify-center",
            )}
            onClick={() => onMobileOpenChange(false)}
          >
            <span className="flex h-9 w-9 items-center justify-center rounded-xl border border-border bg-muted">
              <Sparkles className="h-4 w-4" aria-hidden />
            </span>
            {!collapsed ? (
              <span className="text-sm font-semibold tracking-tight">
                {t("common.appName")}
              </span>
            ) : null}
          </Link>

          <div className={cn("flex items-center gap-1", collapsed && "justify-center")}>
            <Button
              type="button"
              variant="ghost"
              size="icon"
              className="hidden h-8 w-8 lg:inline-flex"
              aria-label={collapsed ? t("nav.expand") : t("nav.collapse")}
              onClick={toggleCollapsed}
            >
              {collapsed ? (
                <PanelLeftOpen className="h-4 w-4" />
              ) : (
                <PanelLeftClose className="h-4 w-4" />
              )}
            </Button>
            <Button
              type="button"
              variant="ghost"
              size="icon"
              className="h-8 w-8 lg:hidden"
              aria-label={t("nav.closeMenu")}
              onClick={() => onMobileOpenChange(false)}
            >
              <X className="h-4 w-4" />
            </Button>
          </div>
        </div>
        <div className={cn(collapsed && "flex justify-center")}>
          <SidebarBusinessSwitcher collapsed={collapsed} />
        </div>
        <div className={cn("mt-3", collapsed && "flex justify-center")}>
          {collapsed ? (
            <Tooltip label={t("nav.scanner")} className="flex justify-center">
              <Link
                href="/scan"
                aria-label={t("nav.scanner")}
                data-tour="scanner"
                className="auth-button inline-flex h-10 w-10 items-center justify-center rounded-lg border border-border bg-muted !text-foreground no-underline transition-colors duration-150 hover:bg-muted/80"
                data-variant="secondary"
                onClick={() => onMobileOpenChange(false)}
              >
                <QrCode className="h-4 w-4" />
              </Link>
            </Tooltip>
          ) : (
            <Link
              href="/scan"
              data-tour="scanner"
              className="auth-button inline-flex h-10 w-full items-center justify-center gap-2 rounded-lg border border-border bg-muted px-3 text-sm font-medium !text-foreground no-underline transition-colors duration-150 hover:bg-muted/80"
              data-variant="secondary"
              onClick={() => onMobileOpenChange(false)}
            >
              <QrCode className="h-4 w-4" aria-hidden />
              {t("nav.scanner")}
            </Link>
          )}
        </div>
      </div>

      <nav
        className={cn(
          "min-h-0 flex-1 overflow-y-auto py-3",
          collapsed ? "flex flex-col items-center px-1" : "px-3",
        )}
        onClick={() => onMobileOpenChange(false)}
      >
        <div className={cn("space-y-2", collapsed && "flex w-full flex-col items-center")}>
          {groups.map((group) => (
            <SidebarNavGroup
              key={group.id}
              group={group}
              pathname={pathname}
              collapsed={collapsed}
              open={
                expanded[group.id] !== undefined
                  ? Boolean(expanded[group.id])
                  : activeGroupId === group.id
              }
              onOpenChange={(open) => setGroupOpen(group.id, open)}
              badges={{
                notifications: unreadNotifications,
                messages: unreadMessages,
              }}
            />
          ))}
        </div>
      </nav>

      <div className={cn("shrink-0 border-t border-border", collapsed ? "p-2" : "p-3")}>
        <div className={cn("flex items-center", collapsed ? "justify-center" : "justify-between gap-2")}>
          {!collapsed ? (
            <div className="min-w-0">
              <p className="truncate text-sm font-medium text-foreground">
                {userName || t("roles.member")}
              </p>
              <p className="truncate text-xs text-muted-foreground">{userEmail || "—"}</p>
            </div>
          ) : null}
          <AccountMenu
            email={userEmail}
            displayName={userName}
            avatarUrl={userAvatarUrl}
          />
        </div>
      </div>
    </aside>
  );

  return (
    <>
      <div className="hidden h-svh shrink-0 lg:block">{sidebarBody}</div>

      {mobileOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden">
          <button
            type="button"
            aria-label={t("nav.closeMenu")}
            className="absolute inset-0 bg-foreground/30"
            onClick={() => onMobileOpenChange(false)}
          />
          <div className="absolute inset-y-0 left-0 w-[min(100%,300px)] max-w-[85vw] pt-[env(safe-area-inset-top)] shadow-xl">
            <div className="h-full [&_aside]:w-full">{sidebarBody}</div>
          </div>
        </div>
      ) : null}
    </>
  );
}
