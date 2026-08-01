"use client";

import Link from "next/link";
import { useEffect, useId, useRef, useState } from "react";
import { Check, ChevronsUpDown, Plus } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage, Separator } from "@/components/ui";
import { VerificationBadge } from "@/components/shared/verification-badge";
import { useBusiness } from "@/lib/business-context";
import { businessInitials, roleLabel } from "@/components/workspace/role-labels";
import { cn } from "@/lib/utils";
import { Tooltip } from "@/components/ui/collapsible";
import { useLocale, useT } from "@/lib/i18n";

export function SidebarBusinessSwitcher({
  collapsed = false,
}: {
  collapsed?: boolean;
}) {
  const { locale } = useLocale();
  const t = useT();
  const business = useBusiness();
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const menuId = useId();
  const active = business.activeBusiness;

  useEffect(() => {
    if (!open) return;
    function onPointerDown(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    }
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") setOpen(false);
    }
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [open]);

  if (!active) return null;

  const trigger = (
    <button
      type="button"
      aria-haspopup="menu"
      aria-expanded={open}
      aria-controls={menuId}
      aria-label={t("workspace.currentBusiness", { name: active.businessName })}
      onClick={() => setOpen((value) => !value)}
      className={cn(
        "flex items-center border border-border bg-card/60 text-left transition-colors duration-150 hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        collapsed
          ? "h-10 w-10 justify-center rounded-xl p-0"
          : "w-full gap-2.5 rounded-xl px-2.5 py-2",
      )}
    >
      {collapsed ? (
        <Avatar className="h-10 w-10 rounded-xl border-0">
          {active.logoUrl ? (
            <AvatarImage src={active.logoUrl} alt="" className="rounded-xl" />
          ) : null}
          <AvatarFallback className="rounded-xl text-xs font-semibold tracking-tight">
            {businessInitials(active.businessName)}
          </AvatarFallback>
        </Avatar>
      ) : (
        <>
          <Avatar className="h-9 w-9 rounded-lg">
            {active.logoUrl ? (
              <AvatarImage src={active.logoUrl} alt="" className="rounded-lg" />
            ) : null}
            <AvatarFallback className="rounded-lg text-xs">
              {businessInitials(active.businessName)}
            </AvatarFallback>
          </Avatar>
          <span className="min-w-0 flex-1">
            <span className="flex min-w-0 items-center gap-1.5">
              <span className="block truncate text-sm font-semibold text-foreground">
                {active.businessName}
              </span>
              <VerificationBadge state={active.verificationState} />
            </span>
            <span className="block truncate text-xs text-muted-foreground">
              {roleLabel(active.role, locale)}
            </span>
          </span>
          <ChevronsUpDown className="h-4 w-4 shrink-0 text-muted-foreground" aria-hidden />
        </>
      )}
    </button>
  );

  return (
    <div
      ref={rootRef}
      className={cn("relative", collapsed && "flex w-full justify-center")}
      data-tour="business-switcher"
    >
      {collapsed ? (
        <Tooltip label={active.businessName} className="flex justify-center">
          {trigger}
        </Tooltip>
      ) : (
        trigger
      )}

      {open ? (
        <div
          id={menuId}
          role="menu"
          className={cn(
            "absolute z-50 mt-2 min-w-[15rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md",
            collapsed ? "left-full top-0 ml-2" : "left-0 right-0",
          )}
        >
          {business.businesses.map((item) => {
            const selected = item.businessId === active.businessId;
            return (
              <button
                key={item.businessId}
                type="button"
                role="menuitemradio"
                aria-checked={selected}
                className={cn(
                  "flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-sm transition-colors duration-150",
                  selected
                    ? "bg-muted text-foreground"
                    : "text-muted-foreground hover:bg-muted/70 hover:text-foreground",
                )}
                onClick={() => {
                  void business.selectBusiness(item.businessId);
                  setOpen(false);
                }}
              >
                <Avatar className="h-8 w-8 rounded-lg">
                  {item.logoUrl ? (
                    <AvatarImage
                      src={item.logoUrl}
                      alt=""
                      className="rounded-lg"
                    />
                  ) : null}
                  <AvatarFallback className="rounded-lg text-[11px]">
                    {businessInitials(item.businessName)}
                  </AvatarFallback>
                </Avatar>
                <span className="min-w-0 flex-1">
                  <span className="flex min-w-0 items-center gap-1.5">
                    <span className="block truncate font-medium text-foreground">
                      {item.businessName}
                    </span>
                    <VerificationBadge state={item.verificationState} />
                  </span>
                  <span className="block truncate text-xs text-muted-foreground">
                    {roleLabel(item.role, locale)}
                  </span>
                </span>
                {selected ? <Check className="h-4 w-4" aria-hidden /> : null}
              </button>
            );
          })}
          <Separator className="my-1" />
          <Link
            href="/select-business"
            role="menuitem"
            className="flex items-center gap-2 rounded-lg px-2.5 py-2 text-sm text-foreground no-underline transition-colors duration-150 hover:bg-muted"
            onClick={() => setOpen(false)}
          >
            {t("workspace.manageBusinesses")}
          </Link>
          <Link
            href="/onboarding/business"
            role="menuitem"
            className="flex items-center gap-2 rounded-lg px-2.5 py-2 text-sm text-foreground no-underline transition-colors duration-150 hover:bg-muted"
            onClick={() => setOpen(false)}
          >
            <Plus className="h-4 w-4 text-muted-foreground" aria-hidden />
            {t("workspace.addBusiness")}
          </Link>
        </div>
      ) : null}
    </div>
  );
}
