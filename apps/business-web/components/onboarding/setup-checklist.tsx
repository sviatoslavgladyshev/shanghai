"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { format } from "date-fns";
import { ChevronDown, Circle, ListChecks, Sparkles } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { useBusiness } from "@/lib/business-context";
import { dateFnsLocale, useLocale, useT } from "@/lib/i18n";
import {
  readBusinessPortalPrefs,
  writeBusinessPortalPrefs,
} from "@/lib/onboarding-prefs";
import { useSetupChecklist } from "@/lib/setup-checklist";
import { cn } from "@/lib/utils";

export function SetupChecklistCard({ enabled }: { enabled: boolean }) {
  const t = useT();
  const { locale } = useLocale();
  const businessId = useBusiness().activeBusinessId;
  const checklist = useSetupChecklist(enabled);
  const [dismissed, setDismissed] = useState(false);
  const [collapsed, setCollapsed] = useState(false);

  useEffect(() => {
    if (!businessId) return;
    const prefs = readBusinessPortalPrefs(businessId);
    setDismissed(Boolean(prefs.setupChecklistDismissed));
    setCollapsed(Boolean(prefs.setupChecklistCollapsed));
  }, [businessId]);

  if (!businessId || dismissed) return null;
  if (checklist.isLoading) {
    return (
      <Card className="rounded-2xl border-border p-4 shadow-sm">
        <div className="h-4 w-40 animate-pulse rounded bg-muted" />
        <div className="mt-3 h-2 w-full animate-pulse rounded-full bg-muted" />
      </Card>
    );
  }

  // After required onboarding/trial, only show incomplete optional stages.
  if (checklist.complete) return null;

  const visibleSteps = checklist.incomplete;
  const trialEndsLabel = checklist.trialEndsAt
    ? format(new Date(checklist.trialEndsAt), "d MMMM yyyy", {
        locale: dateFnsLocale(locale),
      })
    : null;

  return (
    <div className="space-y-3">
      {trialEndsLabel ? (
        <Card className="rounded-2xl border-border p-4 shadow-sm sm:p-5">
          <div className="flex items-start gap-3">
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
              <Sparkles className="h-4 w-4 text-muted-foreground" aria-hidden />
            </span>
            <div>
              <h2 className="m-0 text-base font-semibold text-foreground">
                {t("setup.trialStarted")}
              </h2>
              <p className="mt-1 text-sm text-muted-foreground">
                {t("setup.trialActive", { date: trialEndsLabel })}
              </p>
            </div>
          </div>
        </Card>
      ) : null}

      <Card
        className="rounded-2xl border-border p-4 shadow-sm sm:p-5"
        data-tour="setup-checklist"
      >
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div className="flex min-w-0 items-start gap-3">
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
              <ListChecks className="h-4 w-4 text-muted-foreground" aria-hidden />
            </span>
            <div className="min-w-0">
              <h2 className="m-0 text-base font-semibold text-foreground">
                {t("setup.title")}
              </h2>
              <p className="mt-1 text-sm text-muted-foreground">{t("setup.body")}</p>
            </div>
          </div>
          <div className="flex items-center gap-2">
            <Button
              type="button"
              variant="ghost"
              size="sm"
              className="h-9 w-auto"
              onClick={() => {
                const next = !collapsed;
                setCollapsed(next);
                if (businessId) {
                  writeBusinessPortalPrefs(businessId, {
                    setupChecklistCollapsed: next,
                  });
                }
              }}
            >
              <ChevronDown
                className={cn(
                  "h-4 w-4 transition-transform",
                  collapsed && "-rotate-90",
                )}
                aria-hidden
              />
              {collapsed ? t("setup.expand") : t("setup.collapse")}
            </Button>
            <Button
              type="button"
              variant="outline"
              size="sm"
              className="h-9 w-auto"
              onClick={() => {
                setDismissed(true);
                if (businessId) {
                  writeBusinessPortalPrefs(businessId, {
                    setupChecklistDismissed: true,
                  });
                }
              }}
            >
              {t("setup.hide")}
            </Button>
          </div>
        </div>

        <div className="mt-4">
          <div className="mb-1.5 flex items-center justify-between text-xs text-muted-foreground">
            <span>
              {t("setup.progress", {
                done: checklist.doneCount,
                total: checklist.total,
              })}
            </span>
            <span>{checklist.progressPercent}%</span>
          </div>
          <div className="h-2 overflow-hidden rounded-full bg-muted">
            <div
              className="h-full rounded-full bg-primary transition-all"
              style={{ width: `${checklist.progressPercent}%` }}
            />
          </div>
        </div>

        {!collapsed ? (
          <ul className="mt-4 space-y-2">
            {visibleSteps.map((step) => (
              <li
                key={step.id}
                className="flex flex-col gap-2 rounded-xl border border-border px-3 py-3 sm:flex-row sm:items-center sm:justify-between"
              >
                <div className="flex min-w-0 items-start gap-3">
                  <span className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full border border-border text-muted-foreground">
                    <Circle className="h-3.5 w-3.5" aria-hidden />
                  </span>
                  <div className="min-w-0">
                    <p className="m-0 text-sm font-medium text-foreground">
                      {step.title}
                      <span className="ml-2 text-xs font-normal text-muted-foreground">
                        {t("setup.optional")}
                      </span>
                    </p>
                    <p className="m-0 mt-0.5 text-sm text-muted-foreground">
                      {step.description}
                    </p>
                  </div>
                </div>
                <Link
                  href={step.href}
                  className="inline-flex h-9 shrink-0 items-center justify-center rounded-lg border border-border px-3 text-sm font-medium text-foreground transition-colors hover:bg-muted"
                >
                  {step.actionLabel}
                </Link>
              </li>
            ))}
          </ul>
        ) : null}
      </Card>
    </div>
  );
}
