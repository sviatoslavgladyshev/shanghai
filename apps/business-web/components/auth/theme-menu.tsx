"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Check, Monitor, Moon, Sun } from "lucide-react";
import { Button } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { useTheme, type ThemePreference } from "@/lib/theme";
import { cn } from "@/lib/utils";

export function ThemeMenu({ className }: { className?: string }) {
  const t = useT();
  const { preference, resolved, setPreference } = useTheme();
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const menuId = useId();

  const options: Array<{
    id: ThemePreference;
    labelKey:
      | "pages.settings.themeLight"
      | "pages.settings.themeDark"
      | "pages.settings.themeSystem";
    icon: typeof Sun;
  }> = [
    { id: "light", labelKey: "pages.settings.themeLight", icon: Sun },
    { id: "dark", labelKey: "pages.settings.themeDark", icon: Moon },
    { id: "system", labelKey: "pages.settings.themeSystem", icon: Monitor },
  ];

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

  const TriggerIcon = preference === "system" ? Monitor : resolved === "dark" ? Moon : Sun;
  const themeLabel = t("common.theme");

  return (
    <div ref={rootRef} className={cn("relative", className)}>
      <Button
        type="button"
        variant="outline"
        size="icon"
        className="w-10 border-border bg-card/80 shadow-sm backdrop-blur-sm"
        aria-label={themeLabel}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={menuId}
        onClick={() => setOpen((value) => !value)}
      >
        <TriggerIcon className="h-4 w-4" aria-hidden />
      </Button>

      {open ? (
        <div
          id={menuId}
          role="menu"
          aria-label={themeLabel}
          className="absolute right-0 top-[calc(100%+8px)] z-50 min-w-[11.5rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md"
        >
          {options.map(({ id, labelKey, icon: Icon }) => {
            const active = preference === id;
            return (
              <button
                key={id}
                type="button"
                role="menuitemradio"
                aria-checked={active}
                className={cn(
                  "flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-sm transition-colors duration-150",
                  active
                    ? "bg-muted text-foreground"
                    : "text-muted-foreground hover:bg-muted/70 hover:text-foreground",
                )}
                onClick={() => {
                  setPreference(id);
                  setOpen(false);
                }}
              >
                <Icon className="h-4 w-4 shrink-0" aria-hidden />
                <span className="flex-1">{t(labelKey)}</span>
                {active ? <Check className="h-4 w-4" aria-hidden /> : null}
              </button>
            );
          })}
        </div>
      ) : null}
    </div>
  );
}
