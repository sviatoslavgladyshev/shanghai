"use client";

import Link from "next/link";
import { Loader2 } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { AuthCard } from "@/components/auth/auth-card";
import { roleLabel } from "@/components/workspace/role-labels";
import { Alert, Badge, Button, Separator } from "@/components/ui";
import { PortalApiError, apiFetch, publicApiFetch } from "@/lib/api";
import { rememberReturnTo, useAuth } from "@/lib/auth-context";
import { useBusiness, type BusinessRole } from "@/lib/business-context";
import { useLocale, useT } from "@/lib/i18n";

const key = "ateno.pendingBusinessInvitation";

type Preview = {
  businessName: string;
  role: string;
  inviterName: string;
  firstName?: string | null;
  expiresAt: string;
  status: string;
};

export default function Invitation() {
  const params = useSearchParams();
  const auth = useAuth();
  const business = useBusiness();
  const router = useRouter();
  const { locale } = useLocale();
  const t = useT();
  const [token, setToken] = useState("");
  const [preview, setPreview] = useState<Preview>();
  const [error, setError] = useState("");
  const [accepting, setAccepting] = useState(false);
  const autoAcceptStarted = useRef(false);

  useEffect(() => {
    const incoming = params.get("token");
    const value = incoming ?? sessionStorage.getItem(key) ?? "";
    if (incoming) {
      sessionStorage.setItem(key, incoming);
      history.replaceState(null, "", "/invite/business/");
    }
    setToken(value);
    if (!value) {
      setError(t("auth.invitePage.incompleteLink"));
      return;
    }
    void publicApiFetch<Preview>(
      `/business-invitations/preview?token=${encodeURIComponent(value)}`,
    )
      .then(setPreview)
      .catch((e) => {
        sessionStorage.removeItem(key);
        setError(e instanceof Error ? e.message : String(e));
      });
  }, [params, t]);

  const accept = useCallback(async () => {
    if (!token || accepting) return;
    setAccepting(true);
    setError("");
    try {
      const result = await apiFetch<{ businessId: string }>(
        "/business-invitations/accept",
        { method: "POST", body: JSON.stringify({ token }) },
      );
      sessionStorage.removeItem(key);
      localStorage.setItem("ateno.lastBusinessId", result.businessId);
      await business.refreshBusinesses();
      router.replace("/overview");
    } catch (e) {
      if (e instanceof PortalApiError) {
        if (e.code === "INVITATION_EMAIL_MISMATCH") {
          setError(t("auth.invitePage.errors.emailMismatch"));
        } else if (e.code === "INVITATION_ALREADY_USED") {
          setError(t("auth.invitePage.errors.alreadyUsed"));
        } else if (e.code === "INVITATION_EXPIRED") {
          setError(t("auth.invitePage.errors.expired"));
        } else if (e.code === "INVITATION_NOT_FOUND") {
          setError(t("auth.invitePage.errors.notFound"));
        } else {
          setError(e.message);
        }
      } else {
        setError(e instanceof Error ? e.message : String(e));
      }
      setAccepting(false);
    }
  }, [accepting, business, router, t, token]);

  // After sign-in/sign-up, finish the invitation without an extra click.
  useEffect(() => {
    if (
      autoAcceptStarted.current ||
      auth.isLoading ||
      !auth.isAuthenticated ||
      !token ||
      !preview ||
      preview.status !== "pending" ||
      accepting
    ) {
      return;
    }
    autoAcceptStarted.current = true;
    void accept();
  }, [
    accept,
    accepting,
    auth.isAuthenticated,
    auth.isLoading,
    preview,
    token,
  ]);

  const returnTo = "/invite/business";
  const greeting = preview?.firstName?.trim()
    ? t("auth.invitePage.greeting", { name: preview.firstName.trim() })
    : t("auth.invitePage.invitedDefault");
  const roleText = preview
    ? roleLabel(preview.role as BusinessRole, locale)
    : "";
  const expiresLabel = preview
    ? new Date(preview.expiresAt).toLocaleString(
        locale === "zh-Hans" ? "zh-CN" : locale,
      )
    : "";
  const canAccept = preview?.status === "pending";

  return (
    <AuthCard
      title={preview?.businessName ?? t("auth.invitePage.title")}
      description={greeting}
      footer={
        <p className="text-center text-xs text-muted-foreground">
          {t("auth.invitePage.oneTimeLink")}
        </p>
      }
    >
      {error ? <Alert>{error}</Alert> : null}

      {!preview && !error ? (
        <div className="flex items-center gap-2 text-sm text-muted-foreground">
          <Loader2 size={16} className="auth-spin" />
          {t("auth.invitePage.loading")}
        </div>
      ) : null}

      {preview ? (
        <div className="space-y-5">
          <div className="rounded-xl border border-border bg-muted/40 p-4">
            <div className="flex flex-wrap items-center gap-2">
              <Badge>{t("auth.invitePage.badge")}</Badge>
              <Badge className="bg-background text-foreground">
                {roleText || preview.role}
              </Badge>
              {preview.status !== "pending" ? (
                <Badge className="border-destructive/30 bg-destructive/10 text-destructive">
                  {preview.status === "expired"
                    ? t("auth.invitePage.expired")
                    : preview.status}
                </Badge>
              ) : null}
            </div>
            <p className="mt-3 text-sm leading-relaxed text-foreground">
              {t("auth.invitePage.inviterMessage", {
                inviter: preview.inviterName,
                business: preview.businessName,
                role: roleText || preview.role,
              })}
            </p>
            <p className="mt-2 text-xs text-muted-foreground">
              {t("auth.invitePage.validUntil", { date: expiresLabel })}
            </p>
          </div>

          <Separator />

          {auth.isLoading || (auth.isAuthenticated && canAccept && accepting) ? (
            <div className="flex items-center gap-2 text-sm text-muted-foreground">
              <Loader2 size={16} className="auth-spin" />
              {auth.isLoading
                ? t("auth.invitePage.checkingSession")
                : t("auth.invitePage.addingToTeam")}
            </div>
          ) : auth.isAuthenticated ? (
            <Button
              type="button"
              disabled={accepting || !canAccept}
              onClick={() => void accept()}
            >
              {accepting ? (
                <>
                  <Loader2 size={16} className="auth-spin" />
                  {t("auth.invitePage.adding")}
                </>
              ) : canAccept ? (
                t("auth.invitePage.accept")
              ) : (
                t("auth.invitePage.unavailable")
              )}
            </Button>
          ) : (
            <div className="grid gap-2.5">
              <Link
                href={`/sign-in?returnTo=${encodeURIComponent(returnTo)}`}
                onClick={() => rememberReturnTo(returnTo)}
                className="auth-button inline-flex h-11 w-full items-center justify-center gap-2 rounded-lg bg-primary px-4 text-sm font-medium !text-primary-foreground transition-colors hover:bg-primary/90"
              >
                {t("auth.signIn")}
              </Link>
              <Link
                href="/sign-up"
                onClick={() => rememberReturnTo(returnTo)}
                className="auth-button inline-flex h-11 w-full items-center justify-center gap-2 rounded-lg border border-border bg-background px-4 text-sm font-medium text-foreground transition-colors hover:bg-muted"
              >
                {t("auth.signUpPage.createAccount")}
              </Link>
            </div>
          )}
        </div>
      ) : null}
    </AuthCard>
  );
}
