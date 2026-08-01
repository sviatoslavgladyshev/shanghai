"use client";

import Link from "next/link";
import { Building2, LogOut, Plus } from "lucide-react";
import { Button } from "@/components/ui";
import { useT } from "@/lib/i18n";

export function EmptyBusinessState({
  canCreate,
  onSignOut,
  signingOut,
}: {
  canCreate: boolean;
  onSignOut: () => void;
  signingOut?: boolean;
}) {
  const t = useT();

  return (
    <div className="flex flex-col items-center px-2 py-6 text-center">
      <span className="mb-4 flex h-12 w-12 items-center justify-center rounded-xl border border-border bg-muted">
        <Building2 className="h-5 w-5 text-muted-foreground" aria-hidden />
      </span>
      <h2 className="m-0 text-lg font-semibold tracking-tight text-foreground">
        {t("workspace.emptyTitle")}
      </h2>
      <p className="mt-2 max-w-sm text-sm text-muted-foreground">
        {t("workspace.emptyBody")}
      </p>
      <div className="mt-6 flex w-full flex-col gap-2.5">
        {canCreate ? (
          <Link
            href="/onboarding/business"
            className="auth-button inline-flex h-11 w-full items-center justify-center gap-2 rounded-lg bg-primary px-4 text-sm font-medium !text-primary-foreground no-underline transition-colors duration-150 hover:bg-primary/90"
            data-variant="default"
          >
            <Plus className="h-4 w-4" aria-hidden />
            {t("workspace.createBusiness")}
          </Link>
        ) : null}
        <Button
          type="button"
          variant="outline"
          className="w-full"
          disabled={signingOut}
          onClick={onSignOut}
        >
          <LogOut className="h-4 w-4" aria-hidden />
          {signingOut ? t("common.signingOut") : t("common.signOut")}
        </Button>
      </div>
    </div>
  );
}
