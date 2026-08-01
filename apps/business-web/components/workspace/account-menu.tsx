"use client";

import { useEffect, useId, useRef, useState } from "react";
import { LogOut, User } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage, Button, Separator } from "@/components/ui";
import { useAuth } from "@/lib/auth-context";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

function initialsFromLabel(value: string) {
  const parts = value.trim().split(/[\s@._-]+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0] ?? ""}${parts[1][0] ?? ""}`.toUpperCase();
}

export function AccountMenu({
  email,
  displayName,
  avatarUrl,
  className,
}: {
  email?: string;
  displayName?: string;
  avatarUrl?: string | null;
  className?: string;
}) {
  const auth = useAuth();
  const t = useT();
  const [open, setOpen] = useState(false);
  const [signingOut, setSigningOut] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const menuId = useId();

  const label = displayName?.trim() || email?.trim() || t("common.account");
  const initials = initialsFromLabel(label);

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

  async function handleSignOut() {
    setSigningOut(true);
    try {
      await auth.signOut();
    } finally {
      setSigningOut(false);
      setOpen(false);
    }
  }

  return (
    <div ref={rootRef} className={cn("relative", className)}>
      <Button
        type="button"
        variant="outline"
        size="icon"
        className="w-10 overflow-hidden border-border bg-card p-0 shadow-sm"
        aria-label={t("workspace.accountMenu")}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={menuId}
        onClick={() => setOpen((value) => !value)}
      >
        <Avatar className="h-10 w-10 rounded-[calc(var(--radius)-2px)] border-0">
          {avatarUrl ? (
            <AvatarImage src={avatarUrl} alt="" className="rounded-none" />
          ) : null}
          <AvatarFallback className="rounded-none text-xs">{initials}</AvatarFallback>
        </Avatar>
      </Button>

      {open ? (
        <div
          id={menuId}
          role="menu"
          aria-label={t("workspace.accountMenu")}
          className="absolute right-0 top-[calc(100%+8px)] z-50 min-w-[15rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md"
        >
          <div className="flex items-start gap-2.5 px-2.5 py-2.5">
            <Avatar className="mt-0.5 h-8 w-8 rounded-lg border-0">
              {avatarUrl ? (
                <AvatarImage src={avatarUrl} alt="" className="rounded-lg" />
              ) : null}
              <AvatarFallback className="rounded-lg bg-muted text-muted-foreground">
                <User className="h-4 w-4" aria-hidden />
              </AvatarFallback>
            </Avatar>
            <div className="min-w-0">
              <p className="truncate text-sm font-medium text-foreground">
                {displayName?.trim() || t("common.user")}
              </p>
              <p className="truncate text-xs text-muted-foreground">
                {email?.trim() || "—"}
              </p>
            </div>
          </div>
          <Separator className="my-1" />
          <button
            type="button"
            role="menuitem"
            disabled={signingOut}
            className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-sm text-foreground transition-colors duration-150 hover:bg-muted disabled:opacity-60"
            onClick={() => void handleSignOut()}
          >
            <LogOut className="h-4 w-4 text-muted-foreground" aria-hidden />
            {signingOut ? t("common.signingOut") : t("common.signOut")}
          </button>
        </div>
      ) : null}
    </div>
  );
}
