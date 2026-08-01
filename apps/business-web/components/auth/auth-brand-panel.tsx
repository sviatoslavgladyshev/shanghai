"use client";

import Link from "next/link";
import {
  BarChart3,
  Building2,
  CalendarCheck2,
  ShieldCheck,
  Users,
} from "lucide-react";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export function AuthBrandPanel({ className }: { className?: string }) {
  const t = useT();

  const benefits = [
    {
      icon: CalendarCheck2,
      label: t("auth.brand.benefitBookings"),
    },
    {
      icon: Users,
      label: t("auth.brand.benefitCustomers"),
    },
    {
      icon: BarChart3,
      label: t("auth.brand.benefitAnalytics"),
    },
  ] as const;

  return (
    <aside
      className={cn(
        "relative hidden overflow-hidden border-r border-border bg-muted/40 lg:flex lg:min-h-svh lg:flex-col",
        className,
      )}
    >
      <div className="auth-brand-glow pointer-events-none absolute inset-0" aria-hidden />
      <div className="auth-brand-grid pointer-events-none absolute inset-0 opacity-60" aria-hidden />

      <div className="relative z-10 flex h-full flex-col px-10 py-10 xl:px-14">
        <Link
          href="/sign-in"
          className="inline-flex w-fit items-center gap-3 text-foreground no-underline transition-opacity duration-150 hover:opacity-80"
        >
          <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-card shadow-sm">
            <Building2 className="h-5 w-5" strokeWidth={1.75} aria-hidden />
          </span>
          <span className="text-[15px] font-semibold tracking-tight">{t("common.appName")}</span>
        </Link>

        <div className="my-auto max-w-lg pb-10 pt-16">
          <h2 className="text-3xl font-semibold tracking-tight text-foreground xl:text-4xl xl:leading-[1.15]">
            {t("auth.brand.headline")}
          </h2>
          <p className="mt-4 max-w-md text-base leading-relaxed text-muted-foreground">
            {t("auth.brand.subheadline")}
          </p>

          <ul className="mt-10 space-y-3">
            {benefits.map(({ icon: Icon, label }) => (
              <li
                key={label}
                className="flex items-center gap-3 text-sm font-medium text-foreground"
              >
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-border bg-card">
                  <Icon className="h-4 w-4 text-muted-foreground" strokeWidth={1.75} aria-hidden />
                </span>
                {label}
              </li>
            ))}
          </ul>
        </div>

        <p className="relative z-10 mt-auto inline-flex items-center gap-2 text-xs text-muted-foreground">
          <ShieldCheck className="h-3.5 w-3.5" aria-hidden />
          {t("auth.brand.secureAccess")}
        </p>
      </div>
    </aside>
  );
}
