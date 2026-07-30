"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Check, Monitor, Moon, Sun } from "lucide-react";
import { LocaleFlag } from "@/components/i18n/locale-flag";
import {
  LOCALE_LABELS,
  useLocale,
  type AppLocale,
} from "@/lib/i18n";
import { useTheme, type ThemePreference } from "@/lib/theme";
import { cn } from "@/lib/utils";

const themeOptions: Array<{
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

type AppearanceMenuProps = {
  className?: string;
  /** `header` = inline top-bar control; `floating` = fixed bottom-right (auth). */
  variant?: "header" | "floating";
};

export function AppearanceMenu({
  className,
  variant = "header",
}: AppearanceMenuProps) {
  const { preference, resolved, setPreference } = useTheme();
  const { locale, setLocale, locales, t } = useLocale();
  const [open, setOpen] = useState(false);
  const [hovered, setHovered] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const menuId = useId();
  const floating = variant === "floating";
  const shown = floating ? open || hovered : open;
  const TriggerIcon =
    preference === "system" ? Monitor : resolved === "dark" ? Moon : Sun;

  useEffect(() => {
    if (!shown) return;
    function onPointerDown(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) {
        setOpen(false);
        setHovered(false);
      }
    }
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setOpen(false);
        setHovered(false);
      }
    }
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [shown]);

  const panel = (
    <div
      id={menuId}
      role="menu"
      aria-label={`${t("common.theme")} / ${t("common.language")}`}
      className={cn(
        "rounded-2xl border border-border bg-card p-3 shadow-lg",
        floating
          ? "absolute bottom-full right-0 mb-2 w-[15.5rem]"
          : "absolute right-0 top-full z-40 mt-2 w-[15.5rem]",
      )}
    >
      <section aria-label={t("common.theme")}>
        <p className="px-1 text-[11px] font-medium uppercase tracking-wide text-muted-foreground">
          {t("common.theme")}
        </p>
        <div className="mt-1.5 space-y-0.5">
          {themeOptions.map(({ id, labelKey, icon: Icon }) => {
            const active = preference === id;
            return (
              <button
                key={id}
                type="button"
                role="menuitemradio"
                aria-checked={active}
                className={cn(
                  "flex w-full items-center gap-2 rounded-xl px-2.5 py-2 text-left text-sm transition-colors",
                  active
                    ? "bg-muted text-foreground"
                    : "text-muted-foreground hover:bg-muted/70 hover:text-foreground",
                )}
                onClick={() => setPreference(id)}
              >
                <Icon className="h-4 w-4 shrink-0" aria-hidden />
                <span className="flex-1">{t(labelKey)}</span>
                {active ? (
                  <Check className="h-3.5 w-3.5" aria-hidden />
                ) : null}
              </button>
            );
          })}
        </div>
      </section>

      <section className="mt-3" aria-label={t("common.language")}>
        <p className="px-1 text-[11px] font-medium uppercase tracking-wide text-muted-foreground">
          {t("common.language")}
        </p>
        <div className="mt-1.5 space-y-0.5">
          {locales.map((item: AppLocale) => {
            const active = locale === item;
            return (
              <button
                key={item}
                type="button"
                role="menuitemradio"
                aria-checked={active}
                className={cn(
                  "flex w-full items-center justify-between rounded-xl px-2.5 py-2 text-left text-sm transition-colors",
                  active
                    ? "bg-muted font-medium text-foreground"
                    : "text-muted-foreground hover:bg-muted/70 hover:text-foreground",
                )}
                onClick={() => setLocale(item)}
              >
                <span className="flex items-center gap-2.5">
                  <LocaleFlag locale={item} />
                  <span>{LOCALE_LABELS[item]}</span>
                </span>
                {active ? (
                  <Check className="h-3.5 w-3.5" aria-hidden />
                ) : null}
              </button>
            );
          })}
        </div>
      </section>
    </div>
  );

  const trigger = (
    <button
      type="button"
      className={cn(
        "inline-flex shrink-0 items-center justify-center border border-border bg-card text-foreground transition-colors duration-150",
        "hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        floating
          ? cn(
              "h-11 w-11 rounded-xl shadow-sm",
              shown && "bg-muted shadow-md",
            )
          : cn("h-9 w-9 rounded-lg", open && "bg-muted"),
      )}
      aria-label={`${t("common.theme")} / ${t("common.language")}`}
      aria-haspopup="menu"
      aria-expanded={shown}
      aria-controls={menuId}
      onClick={() => setOpen((value) => !value)}
      onFocus={() => {
        if (floating) setHovered(true);
      }}
    >
      <TriggerIcon className="h-4 w-4" aria-hidden />
    </button>
  );

  if (floating) {
    return (
      <div
        ref={rootRef}
        className={cn(
          "pointer-events-auto fixed bottom-4 right-4 z-[60] sm:bottom-5 sm:right-5",
          "pb-[env(safe-area-inset-bottom)] pr-[env(safe-area-inset-right)]",
          className,
        )}
        onMouseEnter={() => setHovered(true)}
        onMouseLeave={() => {
          if (!open) setHovered(false);
        }}
      >
        <div className="relative">
          {shown ? panel : null}
          {trigger}
        </div>
      </div>
    );
  }

  return (
    <div ref={rootRef} className={cn("relative", className)}>
      {trigger}
      {open ? panel : null}
    </div>
  );
}
