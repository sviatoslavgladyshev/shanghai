"use client";

import { useEffect, useRef } from "react";
import { apiFetch } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
import { isAppLocale, useLocale, type AppLocale } from "@/lib/i18n";

/**
 * Keeps portal locale in sync with the authenticated user profile when possible.
 * Local preference wins after the user explicitly picks a language.
 */
export function LocaleSync() {
  const auth = useAuth();
  const { locale, setLocale } = useLocale();
  const hydratedFromProfile = useRef(false);
  const lastSynced = useRef<AppLocale | null>(null);

  useEffect(() => {
    if (!auth.isAuthenticated || auth.isLoading) return;
    let cancelled = false;

    void (async () => {
      try {
        const me = await apiFetch<{
          user?: { preferredLanguage?: string | null };
          preferredLanguage?: string | null;
        }>("/me");
        if (cancelled) return;
        const preferred =
          me.user?.preferredLanguage ?? me.preferredLanguage ?? null;
        if (
          !hydratedFromProfile.current &&
          isAppLocale(preferred) &&
          preferred !== locale
        ) {
          const hasLocal = (() => {
            try {
              return Boolean(localStorage.getItem("ateno.locale"));
            } catch {
              return false;
            }
          })();
          if (!hasLocal) {
            setLocale(preferred);
            lastSynced.current = preferred;
            hydratedFromProfile.current = true;
            return;
          }
        }
        hydratedFromProfile.current = true;
        if (lastSynced.current === locale) return;
        lastSynced.current = locale;
        await apiFetch("/me", {
          method: "PATCH",
          body: JSON.stringify({ preferredLanguage: locale }),
        });
      } catch {
        /* ignore profile sync failures offline / mock gaps */
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [auth.isAuthenticated, auth.isLoading, locale, setLocale]);

  return null;
}
