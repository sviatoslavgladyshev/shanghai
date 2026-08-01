"use client";

import { FormEvent, useState } from "react";
import { ArrowLeft, Check, ChevronDown } from "lucide-react";
import { Button, FormMessage, Input, Label } from "@/components/ui";
import { BUSINESS_CATEGORY_IDS, type BusinessCategoryId } from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import { ImportedFieldBadge } from "./imported-field-badge";
import type { ImportDraft } from "./types";
import { guessBusinessCategoryFromAmap } from "./amap-category";

function FieldMark({ kind }: { kind: "required" | "optional" }) {
  const t = useT();
  if (kind === "required") {
    return (
      <span className="ml-1 text-destructive" aria-hidden>
        *
      </span>
    );
  }
  return (
    <span className="ml-1.5 text-xs font-normal text-muted-foreground">
      ({t("common.optional")})
    </span>
  );
}

export function BusinessImportReview({
  draft,
  onChange,
  onFinish,
  onBack,
  importing,
}: {
  draft: ImportDraft;
  onChange: (patch: Partial<ImportDraft>) => void;
  onFinish: () => void;
  onBack: () => void;
  importing: boolean;
}) {
  const t = useT();
  const [attempted, setAttempted] = useState(false);
  const [showMore, setShowMore] = useState(false);

  const nameRuMissing = draft.nameRu.trim().length === 0;
  const categoryMissing = !draft.category;
  const emailMissing = draft.contactEmail.trim().length === 0;
  const emailInvalid =
    !emailMissing && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(draft.contactEmail.trim());

  const canProceed = !nameRuMissing && !categoryMissing && !emailMissing && !emailInvalid;

  const importedNameZh = (draft.poi.nameZh ?? draft.poi.name ?? "").trim();
  const importedCategory = guessBusinessCategoryFromAmap(
    draft.poi.categoryName ?? null,
    draft.poi.nameZh ?? draft.poi.name ?? null,
  );
  const importedAddress =
    draft.poi.addressZh || draft.poi.address || "";
  const importedPhone = draft.poi.telephone || "";
  const importedHours = draft.poi.openingHours || "";

  const submit = (event: FormEvent) => {
    event.preventDefault();
    setAttempted(true);
    if (canProceed) onFinish();
  };

  const showNameRuError = attempted && nameRuMissing;
  const showCategoryError = attempted && categoryMissing;
  const showEmailError = attempted && (emailMissing || emailInvalid);

  return (
    <form className="grid gap-4" onSubmit={submit} noValidate>
      <div>
        <h1 className="m-0 text-2xl font-semibold">{t("onboarding.import.reviewTitle")}</h1>
        <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.import.reviewBody")}</p>
      </div>

      <div className="rounded-xl border border-border bg-muted/30 p-3 text-sm">
        <p className="m-0 font-medium">{importedNameZh || draft.nameRu}</p>
        {importedAddress ? (
          <p className="mt-1 text-muted-foreground">{importedAddress}</p>
        ) : null}
        <div className="mt-2 flex flex-wrap gap-x-3 gap-y-1 text-muted-foreground">
          {importedPhone ? (
            <span>
              {t("onboarding.import.phone")}: {importedPhone}
            </span>
          ) : null}
          {importedHours ? (
            <span>
              {t("onboarding.import.hours")}: {importedHours}
            </span>
          ) : (
            <span>{t("onboarding.import.hoursDefault")}</span>
          )}
        </div>
        <p className="mt-2 text-xs text-muted-foreground">
          {t("onboarding.import.bootstrapHint")}
        </p>
      </div>

      <div className="grid gap-2">
        <Label htmlFor="name-ru">
          {t("onboarding.import.nameRu")}
          <FieldMark kind="required" />
        </Label>
        <Input
          id="name-ru"
          required
          aria-required
          aria-invalid={showNameRuError}
          value={draft.nameRu}
          onChange={(e) => onChange({ nameRu: e.target.value })}
          className={cn(showNameRuError && "border-destructive focus-visible:ring-destructive/30")}
        />
        {showNameRuError ? (
          <FormMessage>{t("onboarding.import.fieldRequired")}</FormMessage>
        ) : (
          <p className="m-0 text-xs text-muted-foreground">
            {t("onboarding.import.nameRuHint")}
          </p>
        )}
      </div>

      <div className="grid gap-2">
        <Label htmlFor="name-zh">
          {t("onboarding.import.nameZh")}
          <ImportedFieldBadge
            visible={draft.nameZh.trim().length > 0 && draft.nameZh.trim() === importedNameZh}
          />
        </Label>
        <Input
          id="name-zh"
          value={draft.nameZh}
          onChange={(e) => onChange({ nameZh: e.target.value })}
          readOnly
          className="bg-muted/40"
        />
      </div>

      <div className="grid gap-2">
        <Label htmlFor="category">
          {t("onboarding.import.category")}
          <FieldMark kind="required" />
          <ImportedFieldBadge
            visible={
              Boolean(draft.category) &&
              importedCategory === (draft.category as BusinessCategoryId)
            }
          />
        </Label>
        <div className="relative">
          <select
            id="category"
            required
            aria-required
            aria-invalid={showCategoryError}
            className={cn(
              "auth-input flex h-11 w-full appearance-none rounded-lg border border-border bg-background px-3 pr-11 text-sm",
              showCategoryError && "border-destructive focus-visible:ring-destructive/30",
            )}
            value={draft.category}
            onChange={(e) => onChange({ category: e.target.value })}
          >
            <option value="">{t("onboarding.categoryPlaceholder")}</option>
            {BUSINESS_CATEGORY_IDS.map((id) => (
              <option key={id} value={id}>
                {t(`onboarding.categories.${id as BusinessCategoryId}`)}
              </option>
            ))}
          </select>
          <ChevronDown
            className="pointer-events-none absolute right-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            strokeWidth={2}
            aria-hidden
          />
        </div>
        {showCategoryError ? (
          <FormMessage>{t("onboarding.import.fieldRequired")}</FormMessage>
        ) : null}
      </div>

      <div className="grid gap-2">
        <Label htmlFor="contact-email">
          {t("onboarding.import.contactEmail")}
          <FieldMark kind="required" />
        </Label>
        <Input
          id="contact-email"
          type="email"
          required
          aria-required
          aria-invalid={showEmailError}
          autoComplete="email"
          value={draft.contactEmail}
          onChange={(e) => onChange({ contactEmail: e.target.value })}
          className={cn(showEmailError && "border-destructive focus-visible:ring-destructive/30")}
        />
        {showEmailError ? (
          <FormMessage>
            {emailMissing
              ? t("onboarding.import.fieldRequired")
              : t("onboarding.import.emailInvalid")}
          </FormMessage>
        ) : null}
      </div>

      <button
        type="button"
        className="flex items-center justify-between rounded-lg border border-border px-3 py-2 text-left text-sm hover:bg-muted/50"
        onClick={() => setShowMore((value) => !value)}
        aria-expanded={showMore}
      >
        <span>{t("onboarding.import.moreOptional")}</span>
        <ChevronDown
          className={cn("h-4 w-4 transition-transform", showMore && "rotate-180")}
          aria-hidden
        />
      </button>

      {showMore ? (
        <div className="grid gap-4 rounded-xl border border-dashed border-border p-3">
          <div className="grid gap-2">
            <Label htmlFor="name-en">
              {t("onboarding.import.nameEn")}
              <FieldMark kind="optional" />
            </Label>
            <Input
              id="name-en"
              value={draft.nameEn}
              onChange={(e) => onChange({ nameEn: e.target.value })}
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="description">
              {t("onboarding.import.descriptionRu")}
              <FieldMark kind="optional" />
            </Label>
            <textarea
              id="description"
              className="auth-input min-h-24 rounded-lg border border-border bg-background p-3 text-sm"
              value={draft.descriptionRu}
              onChange={(e) => onChange({ descriptionRu: e.target.value })}
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="telegram">
              {t("onboarding.import.telegram")}
              <FieldMark kind="optional" />
            </Label>
            <Input
              id="telegram"
              value={draft.telegramHandle}
              onChange={(e) => onChange({ telegramHandle: e.target.value })}
              placeholder="@handle"
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="whatsapp">
              {t("onboarding.import.whatsapp")}
              <FieldMark kind="optional" />
            </Label>
            <Input
              id="whatsapp"
              value={draft.whatsappNumber}
              onChange={(e) => onChange({ whatsappNumber: e.target.value })}
              placeholder="+86…"
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="wechat">
              {t("onboarding.import.wechat")}
              <FieldMark kind="optional" />
            </Label>
            <Input
              id="wechat"
              value={draft.wechatId}
              onChange={(e) => onChange({ wechatId: e.target.value })}
            />
          </div>
          <div className="grid gap-2">
            <Label htmlFor="licence">{t("onboarding.import.licenceOptional")}</Label>
            <textarea
              id="licence"
              className="auth-input min-h-20 rounded-lg border border-border bg-background p-3 text-sm"
              value={draft.claimEvidence}
              onChange={(e) => onChange({ claimEvidence: e.target.value })}
            />
          </div>
        </div>
      ) : null}

      <label className="flex items-start gap-2 text-sm">
        <input
          type="checkbox"
          className="mt-1"
          checked={draft.submitClaim}
          onChange={(e) => onChange({ submitClaim: e.target.checked })}
        />
        <span>{t("onboarding.import.submitClaim")}</span>
      </label>
      <p className="m-0 text-xs text-muted-foreground">
        {t("onboarding.import.claimPendingNote")}
      </p>

      <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between">
        <Button type="button" variant="outline" disabled={importing} onClick={onBack}>
          <ArrowLeft className="h-4 w-4" />
          {t("common.back")}
        </Button>
        <Button type="submit" disabled={importing}>
          <span className="inline-flex items-center gap-2">
            {importing ? t("onboarding.import.importing") : t("onboarding.import.finishImport")}
            <Check className="h-4 w-4" />
          </span>
        </Button>
      </div>
    </form>
  );
}
