import { apiFetch } from "./api";
import { safeReturnTo } from "./auth-utils";
import { BUSINESS_STORAGE_KEY } from "./business-context";

type Identity = { memberships: Array<{ businessId: string }> };

export function workspaceDestination(membershipCount: number) {
  if (membershipCount === 0) return "/onboarding/business";
  if (membershipCount === 1) return "/overview";
  return "/select-business";
}

function readPersistedBusinessId() {
  if (typeof window === "undefined") return null;
  try {
    return localStorage.getItem(BUSINESS_STORAGE_KEY);
  } catch {
    return null;
  }
}

export async function resolvePostAuthDestination(requested: string | null) {
  const safe = requested ? safeReturnTo(requested) : null;
  // Explicit deep links, especially invitation acceptance, take precedence.
  if (safe && safe !== "/overview" && safe !== "/") return safe;

  const identity = await apiFetch<Identity>("/me");
  const memberships = identity.memberships ?? [];
  if (memberships.length === 0) return "/onboarding/business";
  if (memberships.length === 1) return "/overview";

  const persisted = readPersistedBusinessId();
  const restored =
    !!persisted && memberships.some((m) => m.businessId === persisted);
  if (restored) return "/overview";
  return "/select-business";
}
