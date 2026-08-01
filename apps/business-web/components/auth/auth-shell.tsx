"use client";

import { usePathname } from "next/navigation";
import { Building2 } from "lucide-react";
import { AppearanceMenu } from "@/components/appearance-menu";
import { AuthBrandPanel } from "@/components/auth/auth-brand-panel";
import { useT } from "@/lib/i18n";

export function AuthShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const t = useT();

  return (
    <main className="relative min-h-svh bg-background lg:grid lg:grid-cols-2">
      <AuthBrandPanel />

      <section className="relative flex min-h-svh items-center justify-center bg-background px-5 py-10 sm:px-6 lg:px-10">
        <div className="w-full max-w-[440px]">
          <div className="mb-8 flex w-full items-center gap-3 lg:hidden">
            <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-card">
              <Building2 className="h-5 w-5" strokeWidth={1.75} aria-hidden />
            </span>
            <div>
              <p className="text-sm font-semibold tracking-tight text-foreground">
                {t("common.appName")}
              </p>
              <p className="text-xs text-muted-foreground">{t("auth.forPartners")}</p>
            </div>
          </div>

          <div key={pathname} className="auth-panel-enter">
            {children}
          </div>
        </div>
      </section>

      <AppearanceMenu variant="floating" />
    </main>
  );
}
