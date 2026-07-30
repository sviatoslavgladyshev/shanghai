"use client";

import { FormEvent, useState } from "react";
import { ArrowLeft, ArrowRight, ChevronDown } from "lucide-react";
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
  onNext,
  onBack,
}: {
  draft: ImportDraft;
  onChange: (patch: Partial<ImportDraft>) => void;
  onNext: () => void;
  onBack: () => void;
}) {
  const t = useT();
  const [attempted, setAttempted] = useState(false);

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

  const submit = (event: FormEvent) => {
    event.preventDefault();
    setAttempted(true);
    if (canProceed) onNext();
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

      <div className="grid gap-2">
        <Label htmlFor="name-ru">
          {t("onboarding.import.nameRu")}
          <FieldMark kind="required" />
          <ImportedFieldBadge visible={false} />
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
        ) : null}
      </div>

      <div className="grid gap-2">
        <Label htmlFor="name-zh">
          {t("onboarding.import.nameZh")}
          <FieldMark kind="optional" />
          <ImportedFieldBadge
            visible={draft.nameZh.trim().length > 0 && draft.nameZh.trim() === importedNameZh}
          />
        </Label>
        <Input
          id="name-zh"
          value={draft.nameZh}
          onChange={(e) => onChange({ nameZh: e.target.value })}
        />
      </div>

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

      <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-between">
        <Button type="button" variant="outline" onClick={onBack}>
          <ArrowLeft className="h-4 w-4" />
          {t("common.back")}
        </Button>
        <Button type="submit">
          <span className="inline-flex items-center gap-2">
            {t("common.next")}
            <ArrowRight className="h-4 w-4" />
          </span>
        </Button>
      </div>
    </form>
  );
}
