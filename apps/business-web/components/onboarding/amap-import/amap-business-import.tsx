"use client";

import { useEffect, useState } from "react";
import { apiFetch, PortalApiError } from "@/lib/api";
import {
  BUSINESS_CATEGORY_VALUES,
  type BusinessCategoryId,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { AmapBusinessSearch } from "./amap-business-search";
import { AmapLocationConfirmation } from "./amap-location-confirmation";
import { BusinessClaimStep } from "./business-claim-step";
import { BusinessImportReview } from "./business-import-review";
import type { ImportDraft, MapPoi, MapSearchResult } from "./types";
import { guessBusinessCategoryFromAmap } from "./amap-category";

type Step = "search" | "confirm" | "review" | "claim";

type ImportResponse = {
  business: { id: string };
  membership?: {
    businessId: string;
    businessName: string;
    role: "owner";
    status: "active";
  };
};

function errorMessage(error: unknown, fallback: string) {
  if (error instanceof PortalApiError) return error.message || fallback;
  if (error instanceof Error) return error.message;
  return fallback;
}

const IMPORT_DRAFT_STORAGE_KEY = "ateno.businessOnboarding.importDraft.v1";
const IMPORT_STEP_STORAGE_KEY = "ateno.businessOnboarding.importStep.v1";
const ALL_IMPORT_STEPS: Step[] = ["search", "confirm", "review", "claim"];

function isValidStep(raw: unknown): raw is Step {
  return typeof raw === "string" && ALL_IMPORT_STEPS.includes(raw as Step);
}

export function AmapBusinessImport({
  onComplete,
}: {
  onComplete: (
    businessId: string,
    membership?: {
      businessId: string;
      businessName: string;
      role: "owner";
      status: "active";
    },
  ) => void;
}) {
  const t = useT();
  const [step, setStep] = useState<Step>("search");
  const [draft, setDraft] = useState<ImportDraft>();
  const [importing, setImporting] = useState(false);
  const [error, setError] = useState("");

  // Restore import progress after refresh.
  useEffect(() => {
    if (typeof window === "undefined") return;
    try {
      const raw = localStorage.getItem(IMPORT_DRAFT_STORAGE_KEY);
      if (raw) {
        const restored = JSON.parse(raw) as ImportDraft;
        // Best-effort migration for older drafts / partial restores.
        const restoredPoi = restored.poi ?? ({} as ImportDraft["poi"]);
        const fixedNameZh =
          restored.nameZh ||
          restoredPoi.nameZh ||
          restoredPoi.name ||
          "";
        const fixedCategory =
          restored.category ||
          guessBusinessCategoryFromAmap(
            restoredPoi.categoryName,
            restoredPoi.nameZh ?? restoredPoi.name,
          ) ||
          "";
        setDraft({ ...restored, nameZh: fixedNameZh, category: fixedCategory });
      }
      const rawStep = localStorage.getItem(IMPORT_STEP_STORAGE_KEY);
      if (isValidStep(rawStep)) setStep(rawStep);
    } catch {
      // Ignore corrupted localStorage.
    }
  }, []);

  // Persist import draft + step.
  useEffect(() => {
    if (typeof window === "undefined") return;
    try {
      if (draft) localStorage.setItem(IMPORT_DRAFT_STORAGE_KEY, JSON.stringify(draft));
      else localStorage.removeItem(IMPORT_DRAFT_STORAGE_KEY);
    } catch {
      // Ignore quota/private mode.
    }
  }, [draft]);

  useEffect(() => {
    if (typeof window === "undefined") return;
    try {
      localStorage.setItem(IMPORT_STEP_STORAGE_KEY, step);
    } catch {
      // Ignore quota/private mode.
    }
  }, [step]);

  const clearStoredImportDraft = () => {
    if (typeof window === "undefined") return;
    try {
      localStorage.removeItem(IMPORT_DRAFT_STORAGE_KEY);
      localStorage.removeItem(IMPORT_STEP_STORAGE_KEY);
    } catch {
      /* ignore */
    }
  };

  const select = async (result: MapSearchResult) => {
    setError("");
    try {
      const poi = await apiFetch<MapPoi>(
        `/business/amap/poi/${encodeURIComponent(result.id)}`,
      );
      const latitude = poi.latitude ?? result.latitude;
      const longitude = poi.longitude ?? result.longitude;
      const guessedCategory =
        guessBusinessCategoryFromAmap(
          poi.categoryName ?? result.categoryName,
          poi.nameZh ?? result.nameZh ?? result.name,
        ) ?? null;
      setDraft({
        poi: {
          ...result,
          ...poi,
          id: poi.amapPoiId || result.id,
          amapPoiId: poi.amapPoiId || result.id,
          name: poi.nameZh || result.name,
          address: poi.addressZh || result.address,
          latitude,
          longitude,
        },
        latitude,
        longitude,
        locationAdjustedByOwner: false,
        nameRu: "",
        nameZh: poi.nameZh || result.nameZh || result.name,
        nameEn: "",
        category: guessedCategory ?? "",
        contactEmail: "",
        descriptionRu: "",
        submitClaim: true,
        claimEvidence: "",
      });
      setStep("confirm");
    } catch (err) {
      setError(errorMessage(err, t("onboarding.import.error")));
    }
  };

  const finish = async () => {
    if (!draft) return;
    const categoryId = draft.category as BusinessCategoryId;
    const categoryValue = BUSINESS_CATEGORY_VALUES[categoryId];
    if (!categoryValue) {
      setError(t("common.required"));
      return;
    }
    setImporting(true);
    setError("");
    try {
      const result = await apiFetch<ImportResponse>("/business/amap/import", {
        method: "POST",
        body: JSON.stringify({
          poiId: draft.poi.amapPoiId || draft.poi.id,
          nameRu: draft.nameRu.trim(),
          category: categoryValue,
          contactEmail: draft.contactEmail.trim(),
          countryRegion: "China",
          timezone: "Asia/Shanghai",
          descriptionRu: draft.descriptionRu.trim() || undefined,
          nameEn: draft.nameEn.trim() || undefined,
          latitude: draft.latitude,
          longitude: draft.longitude,
          locationAdjustedByOwner: draft.locationAdjustedByOwner,
          submitClaim: draft.submitClaim,
          claimEvidence: draft.claimEvidence.trim()
            ? { notes: draft.claimEvidence.trim(), method: "manual_review" }
            : undefined,
        }),
      });
      clearStoredImportDraft();
      onComplete(result.business.id, result.membership);
    } catch (err) {
      setError(errorMessage(err, t("onboarding.import.error")));
      setImporting(false);
    }
  };

  if (step === "search") {
    return (
      <>
        <AmapBusinessSearch onSelect={select} />
        {error ? <p className="mt-3 text-sm text-destructive">{error}</p> : null}
      </>
    );
  }

  if (!draft) return null;

  return (
    <div>
      {step === "confirm" ? (
        <AmapLocationConfirmation
          latitude={draft.latitude}
          longitude={draft.longitude}
          poi={{
            name: draft.poi.name,
            nameZh: draft.poi.nameZh,
            address: draft.poi.address,
            telephone: draft.poi.telephone,
            categoryName: draft.poi.categoryName,
            city: draft.poi.city,
            district: draft.poi.district,
          }}
          onSearchAgain={() => setStep("search")}
          onConfirm={(latitude, longitude, adjusted) => {
            setDraft({
              ...draft,
              latitude,
              longitude,
              locationAdjustedByOwner: adjusted,
            });
            setStep("review");
          }}
        />
      ) : null}
      {step === "review" ? (
        <BusinessImportReview
          draft={draft}
          onChange={(patch) => setDraft({ ...draft, ...patch })}
          onBack={() => setStep("confirm")}
          onNext={() => setStep("claim")}
        />
      ) : null}
      {step === "claim" ? (
        <BusinessClaimStep
          draft={draft}
          onChange={(patch) => setDraft({ ...draft, ...patch })}
          onBack={() => setStep("review")}
          onFinish={() => void finish()}
          importing={importing}
        />
      ) : null}
      {error ? <p className="mt-3 text-sm text-destructive">{error}</p> : null}
    </div>
  );
}
