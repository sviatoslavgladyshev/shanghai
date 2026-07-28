"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { AppBootLoader } from "@/components/loading/app-boot-loader";

/**
 * Apple Sign in with Apple JS registers this URL even in popup mode.
 * Popup success never lands here; Hosted UI / redirect fallbacks do.
 * Never log query/hash credentials.
 */
export default function AuthCallback() {
  const router = useRouter();
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const nextError = params.get("error") ?? params.get("error_description");
    if (nextError) {
      setError("Не удалось завершить вход. Возвращаем на страницу входа…");
    }
    const timer = window.setTimeout(() => {
      router.replace("/sign-in");
    }, 50);
    return () => window.clearTimeout(timer);
  }, [router]);

  return (
    <AppBootLoader
      active
      label={error ?? "Перенаправляем на вход…"}
    />
  );
}
