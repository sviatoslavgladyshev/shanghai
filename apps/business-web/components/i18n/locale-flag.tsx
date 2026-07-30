"use client";

import type { AppLocale } from "@/lib/i18n";
import { cn } from "@/lib/utils";

/** Compact SVG flags — no emoji. */
export function LocaleFlag({
  locale,
  className,
}: {
  locale: AppLocale;
  className?: string;
}) {
  return (
    <span
      className={cn(
        "inline-flex h-5 w-7 shrink-0 overflow-hidden rounded-[3px] border border-border/80 bg-muted shadow-sm",
        className,
      )}
      aria-hidden
    >
      {locale === "ru" ? <RuFlag /> : null}
      {locale === "en" ? <GbFlag /> : null}
      {locale === "zh-Hans" ? <CnFlag /> : null}
    </span>
  );
}

function RuFlag() {
  return (
    <svg viewBox="0 0 21 15" className="h-full w-full" preserveAspectRatio="none">
      <rect width="21" height="5" y="0" fill="#fff" />
      <rect width="21" height="5" y="5" fill="#0039a6" />
      <rect width="21" height="5" y="10" fill="#d52b1e" />
    </svg>
  );
}

function GbFlag() {
  return (
    <svg viewBox="0 0 60 30" className="h-full w-full" preserveAspectRatio="none">
      <rect width="60" height="30" fill="#012169" />
      <path d="M0 0 L60 30 M60 0 L0 30" stroke="#fff" strokeWidth="6" />
      <path d="M0 0 L60 30 M60 0 L0 30" stroke="#C8102E" strokeWidth="2" />
      <path d="M30 0 V30 M0 15 H60" stroke="#fff" strokeWidth="10" />
      <path d="M30 0 V30 M0 15 H60" stroke="#C8102E" strokeWidth="6" />
    </svg>
  );
}

function CnFlag() {
  return (
    <svg viewBox="0 0 30 20" className="h-full w-full" preserveAspectRatio="none">
      <rect width="30" height="20" fill="#DE2910" />
      <polygon
        fill="#FFDE00"
        points="5,2.5 5.9,5.2 8.8,5.2 6.45,6.9 7.35,9.6 5,7.9 2.65,9.6 3.55,6.9 1.2,5.2 4.1,5.2"
      />
    </svg>
  );
}
