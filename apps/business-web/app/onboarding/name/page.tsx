"use client";

import { Suspense, useEffect, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { AppBootLoader } from "@/components/loading/app-boot-loader";
import { OwnerNameStep } from "@/components/onboarding/owner-name-step";
import { apiFetch, PortalApiError } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
import { isUnrecoverableAuthError, safeReturnTo } from "@/lib/auth-utils";
import {
  isPlaceholderDisplayName,
  needsOwnerPersonName,
  splitPersonName,
} from "@/lib/display-name";
import { useT } from "@/lib/i18n";

type MeResponse = {
  user: { email: string; displayName: string; lastName?: string | null };
  memberships?: Array<{ businessId: string }>;
};

function destinationAfterName(
  returnTo: string,
  membershipCount: number,
): string {
  if (membershipCount === 0) return "/onboarding/business";
  if (membershipCount > 1 && (returnTo === "/overview" || returnTo === "/")) {
    return "/select-business";
  }
  if (returnTo.startsWith("/onboarding")) return returnTo;
  return returnTo || "/overview";
}

function OwnerNameOnboardingInner() {
  const t = useT();
  const auth = useAuth();
  const router = useRouter();
  const searchParams = useSearchParams();
  const returnTo =
    safeReturnTo(searchParams.get("returnTo")) || "/onboarding/business";
  const [state, setState] = useState<"loading" | "needed" | "ready">("loading");
  const [initials, setInitials] = useState({ firstName: "", lastName: "" });

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(
        `/sign-in?returnTo=${encodeURIComponent(`/onboarding/name?returnTo=${returnTo}`)}`,
      );
    }
  }, [auth.isLoading, auth.isAuthenticated, router, returnTo]);

  useEffect(() => {
    if (auth.isLoading || !auth.isAuthenticated) return;
    let cancelled = false;
    void apiFetch<MeResponse>("/me")
      .then((res) => {
        if (cancelled) return;
        const email = res.user?.email ?? "";
        const displayName = res.user?.displayName ?? "";
        const lastName = res.user?.lastName ?? "";
        const membershipCount = res.memberships?.length ?? 0;
        if (!needsOwnerPersonName({ displayName, lastName, email })) {
          setState("ready");
          router.replace(destinationAfterName(returnTo, membershipCount));
          return;
        }
        const split = isPlaceholderDisplayName(displayName, email)
          ? { firstName: "", lastName: lastName.trim() }
          : splitPersonName(
              lastName.trim() ? `${displayName} ${lastName}` : displayName,
            );
        setInitials({
          firstName: split.firstName,
          lastName: split.lastName || lastName.trim(),
        });
        setState("needed");
      })
      .catch((error) => {
        if (cancelled) return;
        // Dead Cognito session (deleted user, revoked token) — don't fake onboarding.
        if (
          isUnrecoverableAuthError(error) ||
          (error instanceof PortalApiError &&
            (error.status === 401 || error.code === "AUTH_REQUIRED"))
        ) {
          void auth.signOut().finally(() => {
            router.replace(
              `/sign-in?returnTo=${encodeURIComponent(`/onboarding/name?returnTo=${returnTo}`)}`,
            );
          });
          return;
        }
        setState("needed");
      });
    return () => {
      cancelled = true;
    };
  }, [auth.isLoading, auth.isAuthenticated, auth, returnTo, router]);

  async function finishName() {
    setState("ready");
    try {
      const res = await apiFetch<MeResponse>("/me");
      router.replace(
        destinationAfterName(returnTo, res.memberships?.length ?? 0),
      );
    } catch {
      router.replace("/onboarding/business");
    }
  }

  if (auth.isLoading || !auth.isAuthenticated || state === "loading") {
    return (
      <AppBootLoader
        active
        label={
          auth.isLoading ? t("shell.checkingSession") : t("shell.loadingBusiness")
        }
      />
    );
  }

  if (state === "ready") {
    return <AppBootLoader active label={t("shell.loadingBusiness")} />;
  }

  return (
    <OwnerNameStep
      initialFirstName={initials.firstName}
      initialLastName={initials.lastName}
      onSaved={() => {
        void finishName();
      }}
    />
  );
}

export default function OwnerNameOnboardingPage() {
  return (
    <Suspense
      fallback={
        <main className="flex min-h-svh items-center justify-center bg-background">
          <p className="m-0 text-sm text-muted-foreground">…</p>
        </main>
      }
    >
      <OwnerNameOnboardingInner />
    </Suspense>
  );
}
