import { apiFetch } from "./api";
import { safeReturnTo } from "./auth-utils";
import { BUSINESS_STORAGE_KEY } from "./business-context";
import { needsOwnerPersonName } from "./display-name";

type Identity = {
  user?: {
    email?: string | null;
    displayName?: string | null;
    lastName?: string | null;
  };
  memberships: Array<{ businessId: string }>;
};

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

function withPersonNameGate(destination: string, needsName: boolean) {
  if (!needsName) return destination;
  if (destination.startsWith("/onboarding/name")) return destination;
  return `/onboarding/name?returnTo=${encodeURIComponent(destination)}`;
}

export async function resolvePostAuthDestination(requested: string | null) {
  const safe = requested ? safeReturnTo(requested) : null;

  const identity = await apiFetch<Identity>("/me");
  const memberships = identity.memberships ?? [];
  const needsName = needsOwnerPersonName({
    displayName: identity.user?.displayName,
    lastName: identity.user?.lastName,
    email: identity.user?.email,
  });

  // Explicit deep links, especially invitation acceptance, take precedence —
  // but still collect a real person name first when the provider didn't give one.
  if (safe && safe !== "/overview" && safe !== "/") {
    return withPersonNameGate(safe, needsName);
  }

  if (memberships.length === 0) {
    return withPersonNameGate("/onboarding/business", needsName);
  }
  if (memberships.length === 1) {
    return withPersonNameGate("/overview", needsName);
  }

  const persisted = readPersistedBusinessId();
  const restored =
    !!persisted && memberships.some((m) => m.businessId === persisted);
  if (restored) return withPersonNameGate("/overview", needsName);
  return withPersonNameGate("/select-business", needsName);
}
