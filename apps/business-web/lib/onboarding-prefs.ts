const PREFS_VERSION = 1;

export type BusinessPortalPrefs = {
  schemaVersion: number;
  onboardingTourCompletedAt?: string;
  onboardingTourSkippedAt?: string;
  setupChecklistDismissed?: boolean;
  setupChecklistCollapsed?: boolean;
  welcomeOfferDismissed?: boolean;
  completedMiniTours: string[];
};

function storageKey(businessId: string) {
  return `ateno.businessPortalPrefs.${businessId}`;
}

export function readBusinessPortalPrefs(businessId: string): BusinessPortalPrefs {
  if (typeof window === "undefined") {
    return { schemaVersion: PREFS_VERSION, completedMiniTours: [] };
  }
  try {
    const raw = localStorage.getItem(storageKey(businessId));
    if (!raw) return { schemaVersion: PREFS_VERSION, completedMiniTours: [] };
    const parsed = JSON.parse(raw) as BusinessPortalPrefs;
    if (parsed.schemaVersion !== PREFS_VERSION) {
      return { schemaVersion: PREFS_VERSION, completedMiniTours: [] };
    }
    return {
      schemaVersion: PREFS_VERSION,
      completedMiniTours: Array.isArray(parsed.completedMiniTours)
        ? parsed.completedMiniTours
        : [],
      onboardingTourCompletedAt: parsed.onboardingTourCompletedAt,
      onboardingTourSkippedAt: parsed.onboardingTourSkippedAt,
      setupChecklistDismissed: parsed.setupChecklistDismissed,
      setupChecklistCollapsed: parsed.setupChecklistCollapsed,
      welcomeOfferDismissed: parsed.welcomeOfferDismissed,
    };
  } catch {
    return { schemaVersion: PREFS_VERSION, completedMiniTours: [] };
  }
}

export function writeBusinessPortalPrefs(
  businessId: string,
  patch: Partial<BusinessPortalPrefs>,
) {
  if (typeof window === "undefined") return;
  const current = readBusinessPortalPrefs(businessId);
  const next: BusinessPortalPrefs = {
    ...current,
    ...patch,
    schemaVersion: PREFS_VERSION,
    completedMiniTours:
      patch.completedMiniTours ?? current.completedMiniTours ?? [],
  };
  localStorage.setItem(storageKey(businessId), JSON.stringify(next));
  return next;
}
