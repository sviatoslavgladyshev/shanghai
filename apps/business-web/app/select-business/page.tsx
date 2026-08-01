"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { AlertCircle, Building2, Plus } from "lucide-react";
import { AccountMenu } from "@/components/workspace/account-menu";
import { BusinessListItem } from "@/components/workspace/business-list-item";
import { EmptyBusinessState } from "@/components/workspace/empty-business-state";
import {
  Alert,
  AlertDescription,
  AlertTitle,
  Button,
  Card,
  CardContent,
  CardFooter,
  ScrollArea,
  Skeleton,
} from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
import { isUnrecoverableAuthError } from "@/lib/auth-utils";
import {
  BUSINESS_STORAGE_KEY,
  useBusiness,
  type Membership,
} from "@/lib/business-context";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type Identity = {
  user: {
    sub: string;
    email: string;
    displayName: string;
    avatarUrl?: string | null;
  };
  memberships: Membership[];
};

function readLastBusinessId() {
  if (typeof window === "undefined") return undefined;
  try {
    return localStorage.getItem(BUSINESS_STORAGE_KEY) ?? undefined;
  } catch {
    return undefined;
  }
}

function WorkspaceSkeleton() {
  return (
    <div className="space-y-3" aria-hidden>
      <Skeleton className="h-[76px] w-full rounded-xl" />
      <Skeleton className="h-[76px] w-full rounded-xl" />
      <Skeleton className="h-[76px] w-full rounded-xl" />
    </div>
  );
}

export default function SelectBusinessPage() {
  const t = useT();
  const auth = useAuth();
  const business = useBusiness();
  const router = useRouter();
  const [selectingId, setSelectingId] = useState<string | null>(null);
  const [signingOut, setSigningOut] = useState(false);
  const [selectError, setSelectError] = useState("");

  const identity = useQuery({
    queryKey: ["identity"],
    queryFn: () => apiFetch<Identity>("/me"),
    enabled: auth.isAuthenticated && !auth.isLoading,
    retry: false,
  });

  const lastBusinessId = useMemo(() => {
    if (business.isLoading) return undefined;
    return readLastBusinessId();
  }, [business.isLoading, business.businesses]);

  const orderedBusinesses = useMemo(() => {
    const items = [...business.businesses];
    if (!lastBusinessId) return items;
    return items.sort((a, b) => {
      if (a.businessId === lastBusinessId) return -1;
      if (b.businessId === lastBusinessId) return 1;
      return 0;
    });
  }, [business.businesses, lastBusinessId]);

  const canCreate = true;
  const loading = auth.isLoading || business.isLoading;
  const loadError = identity.isError
    ? identity.error instanceof Error
      ? identity.error.message
      : t("workspace.loadUnknownError")
    : "";

  async function handleSelect(id: string) {
    if (selectingId) return;
    setSelectError("");
    setSelectingId(id);
    try {
      await business.selectBusiness(id);
      router.replace("/overview");
    } catch (error) {
      setSelectError(
        error instanceof Error ? error.message : t("workspace.selectFailed"),
      );
      setSelectingId(null);
    }
  }

  async function handleRetry() {
    setSelectError("");
    if (isUnrecoverableAuthError(identity.error)) {
      await handleSignOut();
      return;
    }
    await Promise.all([identity.refetch(), business.refreshBusinesses()]);
  }

  async function handleSignOut() {
    setSigningOut(true);
    try {
      await auth.signOut();
    } finally {
      setSigningOut(false);
    }
  }

  return (
    <main className="flex min-h-svh flex-col bg-background">
      <header className="sticky top-0 z-20 flex h-16 items-center justify-between border-b border-border bg-background/90 px-5 backdrop-blur-sm sm:px-8 lg:px-12">
        <Link
          href="/select-business"
          className="inline-flex items-center gap-2.5 text-foreground no-underline transition-opacity duration-150 hover:opacity-80"
        >
          <span className="flex h-9 w-9 items-center justify-center rounded-xl border border-border bg-card shadow-sm">
            <Building2 className="h-4 w-4" strokeWidth={1.75} aria-hidden />
          </span>
          <span className="text-sm font-semibold tracking-tight">{t("common.appName")}</span>
        </Link>

        <div className="flex items-center gap-2">
          <AccountMenu
            email={identity.data?.user.email}
            displayName={identity.data?.user.displayName}
            avatarUrl={identity.data?.user.avatarUrl}
          />
        </div>
      </header>

      <div className="flex flex-1 flex-col items-center px-5 pb-10 pt-14 sm:px-6 sm:pt-16 lg:px-8 lg:pt-[4.5rem]">
        <div className="mb-7 w-full max-w-[560px] text-center sm:mb-8">
          <h1 className="m-0 text-2xl font-semibold tracking-tight text-foreground sm:text-3xl">
            {t("workspace.selectTitle")}
          </h1>
          <p className="mt-2 text-sm text-muted-foreground sm:text-base">
            {t("workspace.selectSubtitle")}
          </p>
        </div>

        <Card
          className={cn(
            "w-full max-w-[560px] border-border bg-card p-5 shadow-sm sm:p-7",
            "max-sm:border-0 max-sm:bg-transparent max-sm:p-0 max-sm:shadow-none",
          )}
        >
          <CardContent className="p-0 pt-0">
            {loading ? <WorkspaceSkeleton /> : null}

            {!loading && loadError ? (
              <Alert className="flex flex-col items-start gap-3 p-4">
                <div className="flex items-start gap-3">
                  <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
                  <div>
                    <AlertTitle className="text-destructive">
                      {t("workspace.loadFailed")}
                    </AlertTitle>
                    <AlertDescription className="text-destructive/80">
                      {loadError}
                    </AlertDescription>
                  </div>
                </div>
                <Button
                  type="button"
                  variant="outline"
                  className="w-full sm:w-auto"
                  onClick={() => void handleRetry()}
                >
                  {t("common.retry")}
                </Button>
              </Alert>
            ) : null}

            {!loading && !loadError && orderedBusinesses.length === 0 ? (
              <EmptyBusinessState
                canCreate={canCreate}
                signingOut={signingOut}
                onSignOut={() => void handleSignOut()}
              />
            ) : null}

            {!loading && !loadError && orderedBusinesses.length > 0 ? (
              <div className="space-y-4">
                {selectError ? <Alert>{selectError}</Alert> : null}

                <ScrollArea
                  className={cn(
                    orderedBusinesses.length > 4 && "max-h-[400px] pr-1",
                  )}
                >
                  <div className="flex flex-col gap-2.5">
                    {orderedBusinesses.map((item) => (
                      <BusinessListItem
                        key={item.businessId}
                        business={item}
                        isLastUsed={item.businessId === lastBusinessId}
                        selecting={selectingId === item.businessId}
                        disabled={Boolean(selectingId)}
                        onSelect={() => void handleSelect(item.businessId)}
                      />
                    ))}
                  </div>
                </ScrollArea>
              </div>
            ) : null}
          </CardContent>

          {!loading && !loadError && orderedBusinesses.length > 0 && canCreate ? (
            <CardFooter className="p-0 pt-4 max-sm:pt-5">
              <Link
                href="/onboarding/business"
                className="auth-button inline-flex h-11 w-full items-center justify-center gap-2 rounded-lg border border-border bg-transparent px-4 text-sm font-medium !text-foreground no-underline transition-colors duration-150 hover:bg-muted"
                data-variant="outline"
              >
                <Plus className="h-4 w-4" aria-hidden />
                {t("workspace.createNewBusiness")}
              </Link>
            </CardFooter>
          ) : null}
        </Card>
      </div>

      <footer className="pb-6 pt-2 text-center text-xs text-muted-foreground">
        © Ateno
      </footer>
    </main>
  );
}
