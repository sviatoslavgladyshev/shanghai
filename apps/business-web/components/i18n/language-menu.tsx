"use client";

import { useEffect, useRef, useState } from "react";
import { Languages } from "lucide-react";
import { Button } from "@/components/ui";
import { LocaleFlag } from "@/components/i18n/locale-flag";
import {
  LOCALE_LABELS,
  useLocale,
  type AppLocale,
} from "@/lib/i18n";
import { cn } from "@/lib/utils";

export function LanguageMenu({
  className,
  compact = true,
}: {
  className?: string;
  compact?: boolean;
}) {
  const { locale, setLocale, locales, t } = useLocale();
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (!open) return;
    const onDown = (event: MouseEvent) => {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    window.addEventListener("mousedown", onDown);
    window.addEventListener("keydown", onKey);
    return () => {
      window.removeEventListener("mousedown", onDown);
      window.removeEventListener("keydown", onKey);
    };
  }, [open]);

  function choose(next: AppLocale) {
    setLocale(next);
    setOpen(false);
  }

  return (
    <div className={cn("relative", className)} ref={rootRef}>
      <Button
        type="button"
        variant={compact ? "ghost" : "outline"}
        size={compact ? "icon" : "sm"}
        className={cn(compact ? "h-9 w-9" : "h-10 w-auto gap-2 px-3")}
        aria-label={t("common.language")}
        aria-expanded={open}
        onClick={() => setOpen((value) => !value)}
      >
        <Languages className="h-4 w-4" aria-hidden />
        {!compact ? (
          <>
            <LocaleFlag locale={locale} />
            <span className="text-sm">{LOCALE_LABELS[locale]}</span>
          </>
        ) : null}
      </Button>
      {open ? (
        <div
          role="menu"
          className="absolute right-0 top-full z-40 mt-2 min-w-[11rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-lg"
        >
          {locales.map((item) => (
            <button
              key={item}
              type="button"
              role="menuitemradio"
              aria-checked={item === locale}
              className={cn(
                "flex w-full items-center gap-2.5 rounded-lg px-3 py-2.5 text-left text-sm transition-colors hover:bg-muted",
                item === locale && "bg-muted font-medium",
              )}
              onClick={() => choose(item)}
            >
              <LocaleFlag locale={item} />
              <span className="flex-1">{LOCALE_LABELS[item]}</span>
              {item === locale ? <span aria-hidden>✓</span> : null}
            </button>
          ))}
        </div>
      ) : null}
    </div>
  );
}
