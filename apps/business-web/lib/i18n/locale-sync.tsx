"use client";

import { useEffect, useRef } from "react";
import { apiFetch } from "@/lib/api";
import { useAuth } from "@/lib/auth-context";
import { useLocale, type AppLocale } from "@/lib/i18n";

/**
 * Pushes the portal locale to the authenticated profile.
 * Does not pull profile language over the device/browser default — localStorage
 * (explicit pick) or navigator language remain the source of truth for defaults.
 */
export function LocaleSync() {
  const auth = useAuth();
  const { locale } = useLocale();
  const lastSynced = useRef<AppLocale | null>(null);

  useEffect(() => {
    if (!auth.isAuthenticated || auth.isLoading) return;
    if (lastSynced.current === locale) return;
    lastSynced.current = locale;
    let cancelled = false;

    void (async () => {
      try {
        await apiFetch("/me", {
          method: "PATCH",
          body: JSON.stringify({ preferredLanguage: locale }),
        });
      } catch {
        if (!cancelled) lastSynced.current = null;
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [auth.isAuthenticated, auth.isLoading, locale]);

  return null;
}
