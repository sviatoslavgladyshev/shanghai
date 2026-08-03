"use client";

import { useEffect, useRef, useState } from "react";
import { apiFetch, PortalApiError } from "@/lib/api";
import {
  BUSINESS_CATEGORY_VALUES,
  type BusinessCategoryId,
} from "@/lib/china-business-options";
import { useT } from "@/lib/i18n";
import { AmapBusinessSearch } from "./amap-business-search";
import { AmapLocationConfirmation } from "./amap-location-confirmation";
import { BusinessImportReview } from "./business-import-review";
import type { ImportDraft, MapPoi, MapSearchResult } from "./types";
import { guessBusinessCategoryFromAmap } from "./amap-category";

type Step = "search" | "confirm" | "review";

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

const IMPORT_DRAFT_STORAGE_KEY = "ateno.businessOnboarding.importDraft.v2";
const IMPORT_STEP_STORAGE_KEY = "ateno.businessOnboarding.importStep.v2";
const LEGACY_DRAFT_KEYS = [
  "ateno.businessOnboarding.importDraft.v1",
] as const;
const LEGACY_STEP_KEYS = [
  "ateno.businessOnboarding.importStep.v1",
] as const;
const ALL_IMPORT_STEPS: Step[] = ["search", "confirm", "review"];

function isValidStep(raw: unknown): raw is Step {
  return typeof raw === "string" && ALL_IMPORT_STEPS.includes(raw as Step);
}

function emptyOptionalFields() {
  return {
    nameEn: "",
    descriptionRu: "",
    telegramHandle: "",
    whatsappNumber: "",
    wechatId: "",
    submitClaim: true,
    claimEvidence: "",
  };
}

export function AmapBusinessImport({
  onComplete,
  onBackToChooser,
  initialResult,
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
  onBackToChooser?: () => void;
  initialResult?: MapSearchResult | null;
}) {
  const t = useT();
  const [step, setStep] = useState<Step>("search");
  const [draft, setDraft] = useState<ImportDraft>();
  const [importing, setImporting] = useState(false);
  const [error, setError] = useState("");
  const [accountEmail, setAccountEmail] = useState("");
  const seededRef = useRef(false);

  useEffect(() => {
    let cancelled = false;
    void apiFetch<{ user: { email?: string } }>("/me")
      .then((res) => {
        if (cancelled) return;
        const email = res.user?.email?.trim() ?? "";
        if (email) setAccountEmail(email);
      })
      .catch(() => {
        /* optional prefill */
      });
    return () => {
      cancelled = true;
    };
  }, []);

  // Restore import progress after refresh.
  useEffect(() => {
    if (typeof window === "undefined") return;
    try {
      const raw =
        localStorage.getItem(IMPORT_DRAFT_STORAGE_KEY) ??
        LEGACY_DRAFT_KEYS.map((key) => localStorage.getItem(key)).find(Boolean) ??
        null;
      if (raw) {
        const restored = JSON.parse(raw) as ImportDraft;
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
        setDraft({
          ...emptyOptionalFields(),
          ...restored,
          nameZh: fixedNameZh,
          nameRu: restored.nameRu || fixedNameZh,
          category: fixedCategory,
          contactEmail: restored.contactEmail || "",
          telegramHandle: restored.telegramHandle || "",
          whatsappNumber: restored.whatsappNumber || "",
          wechatId: restored.wechatId || "",
        });
      }
      const rawStep =
        localStorage.getItem(IMPORT_STEP_STORAGE_KEY) ??
        LEGACY_STEP_KEYS.map((key) => localStorage.getItem(key)).find(Boolean);
      if (rawStep === "claim") setStep("review");
      else if (isValidStep(rawStep)) setStep(rawStep);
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

  useEffect(() => {
    if (!accountEmail) return;
    setDraft((current) => {
      if (!current || current.contactEmail.trim()) return current;
      return { ...current, contactEmail: accountEmail };
    });
  }, [accountEmail]);

  const clearStoredImportDraft = () => {
    if (typeof window === "undefined") return;
    try {
      localStorage.removeItem(IMPORT_DRAFT_STORAGE_KEY);
      localStorage.removeItem(IMPORT_STEP_STORAGE_KEY);
      for (const key of [...LEGACY_DRAFT_KEYS, ...LEGACY_STEP_KEYS]) {
        localStorage.removeItem(key);
      }
    } catch {
      /* ignore */
    }
  };

  function draftFromSearchResult(
    result: MapSearchResult,
    email: string,
    poi?: MapPoi,
  ): ImportDraft {
    const latitude = poi?.latitude ?? result.latitude;
    const longitude = poi?.longitude ?? result.longitude;
    const guessedCategory =
      guessBusinessCategoryFromAmap(
        poi?.categoryName ?? result.categoryName,
        poi?.nameZh ?? result.nameZh ?? result.name,
      ) ?? null;
    const nameZh = poi?.nameZh || result.nameZh || result.name;
    return {
      poi: {
        ...result,
        ...(poi ?? {}),
        id: poi?.amapPoiId || result.id,
        amapPoiId: poi?.amapPoiId || result.id,
        name: poi?.nameZh || result.name,
        address: poi?.addressZh || result.address,
        latitude,
        longitude,
        openingHours: poi?.openingHours ?? null,
      },
      latitude,
      longitude,
      locationAdjustedByOwner: false,
      nameRu: nameZh,
      nameZh,
      category: guessedCategory ?? "",
      contactEmail: email,
      ...emptyOptionalFields(),
    };
  }

  const select = async (result: MapSearchResult) => {
    setError("");
    // Show confirm immediately from search hit; enrich POI details in background.
    setDraft(draftFromSearchResult(result, accountEmail));
    setStep("confirm");
    try {
      const poi = await apiFetch<MapPoi>(
        `/business/amap/poi/${encodeURIComponent(result.id)}`,
      );
      setDraft(draftFromSearchResult(result, accountEmail, poi));
    } catch (err) {
      setError(errorMessage(err, t("onboarding.import.error")));
    }
  };

  useEffect(() => {
    if (!initialResult || seededRef.current) return;
    seededRef.current = true;
    void select(initialResult);
    // Seed once when arriving from manual name suggestions.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [initialResult]);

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
          nameRu: draft.nameRu.trim() || undefined,
          nameZh: draft.nameZh.trim() || undefined,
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
          telegramHandle: draft.telegramHandle.trim() || undefined,
          whatsappNumber: draft.whatsappNumber.trim() || undefined,
          wechatId: draft.wechatId.trim() || undefined,
          createWelcomeCoupon: true,
          createDefaultService: true,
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
      <div className="grid gap-4">
        <AmapBusinessSearch
          onSelect={select}
          onBack={onBackToChooser}
        />
        {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
      </div>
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
            openingHours: draft.poi.openingHours,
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
          onFinish={() => void finish()}
          importing={importing}
        />
      ) : null}
      {error ? <p className="mt-3 text-sm text-destructive">{error}</p> : null}
    </div>
  );
}
