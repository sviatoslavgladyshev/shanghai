"use client";

import { Suspense, useEffect } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { AppBootLoader } from "@/components/loading/app-boot-loader";
import { OwnerNameStep } from "@/components/onboarding/owner-name-step";
import { apiFetch } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
import { safeReturnTo } from "@/lib/auth-utils";
import {
  isPlaceholderDisplayName,
  needsOwnerPersonName,
  splitPersonName,
} from "@/lib/display-name";
import { useT } from "@/lib/i18n";
import { useState } from "react";

function OwnerNameOnboardingInner() {
  const t = useT();
  const auth = useAuth();
  const router = useRouter();
  const searchParams = useSearchParams();
  const returnTo = safeReturnTo(searchParams.get("returnTo")) || "/onboarding/business";
  const [state, setState] = useState<"loading" | "needed" | "ready">("loading");
  const [initials, setInitials] = useState({ firstName: "", lastName: "" });

  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(`/sign-in?returnTo=${encodeURIComponent(`/onboarding/name?returnTo=${returnTo}`)}`);
    }
  }, [auth.isLoading, auth.isAuthenticated, router, returnTo]);

  useEffect(() => {
    if (auth.isLoading || !auth.isAuthenticated) return;
    let cancelled = false;
    void apiFetch<{
      user: { email: string; displayName: string; lastName?: string | null };
    }>("/me")
      .then((res) => {
        if (cancelled) return;
        const email = res.user?.email ?? "";
        const displayName = res.user?.displayName ?? "";
        const lastName = res.user?.lastName ?? "";
        if (!needsOwnerPersonName({ displayName, lastName, email })) {
          setState("ready");
          router.replace(returnTo);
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
      .catch(() => {
        if (!cancelled) setState("needed");
      });
    return () => {
      cancelled = true;
    };
  }, [auth.isLoading, auth.isAuthenticated, returnTo, router]);

  if (auth.isLoading || !auth.isAuthenticated || state === "loading") {
    return (
      <AppBootLoader
        active
        label={auth.isLoading ? t("shell.checkingSession") : t("shell.redirectingSignIn")}
      />
    );
  }

  if (state === "ready") {
    return <AppBootLoader active label={t("shell.redirectingSignIn")} />;
  }

  return (
    <OwnerNameStep
      initialFirstName={initials.firstName}
      initialLastName={initials.lastName}
      onSaved={() => router.replace(returnTo)}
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
