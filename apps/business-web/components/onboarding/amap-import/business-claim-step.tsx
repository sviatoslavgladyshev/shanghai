"use client";

import { Button, Label } from "@/components/ui";
import { ArrowLeft, Check } from "lucide-react";
import { useT } from "@/lib/i18n";
import type { ImportDraft } from "./types";

export function BusinessClaimStep({ draft, onChange, onBack, onFinish, importing }: { draft: ImportDraft; onChange: (patch: Partial<ImportDraft>) => void; onBack: () => void; onFinish: () => void; importing: boolean }) {
  const t = useT();
  return <div className="grid gap-5"><div><h1 className="m-0 text-2xl font-semibold">{t("onboarding.import.claimTitle")}</h1><p className="mt-2 text-sm text-muted-foreground">{t("onboarding.import.claimBody")}</p></div>
    <p className="rounded-xl border border-border bg-muted/40 p-3 text-sm text-muted-foreground">{t("onboarding.import.claimPendingNote")}</p>
    <p className="text-sm text-muted-foreground">{t("onboarding.import.smsUnavailable")}</p>
    <div className="grid gap-2"><Label htmlFor="licence">{t("onboarding.import.licenceOptional")}</Label><textarea id="licence" className="auth-input min-h-24 rounded-lg border border-border bg-background p-3 text-sm" value={draft.claimEvidence} onChange={(e) => onChange({ claimEvidence: e.target.value })} /></div>
    <label className="flex items-start gap-2 text-sm"><input type="checkbox" checked={draft.submitClaim} onChange={(e) => onChange({ submitClaim: e.target.checked })} /><span>{t("onboarding.import.submitClaim")}</span></label>
    <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between"><Button type="button" variant="outline" disabled={importing} onClick={onBack}><ArrowLeft className="h-4 w-4" />{t("common.back")}</Button><Button type="button" disabled={importing} onClick={onFinish}><span className="inline-flex items-center gap-2">{importing ? t("onboarding.import.importing") : t("onboarding.import.finishImport")}<Check className="h-4 w-4" /></span></Button></div>
  </div>;
}
