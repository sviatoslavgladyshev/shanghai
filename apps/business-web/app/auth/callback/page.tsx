"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";

/**
 * Apple Sign in with Apple JS registers this URL even in popup mode.
 * Popup success never lands here; Hosted UI / redirect fallbacks do.
 * Never log query/hash credentials.
 */
export default function AuthCallback() {
  const router = useRouter();
  const [message, setMessage] = useState("Перенаправляем на вход…");

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const error = params.get("error") ?? params.get("error_description");
    if (error) {
      setMessage("Не удалось завершить вход. Возвращаем на страницу входа…");
    }
    const timer = window.setTimeout(() => {
      router.replace("/sign-in");
    }, 50);
    return () => window.clearTimeout(timer);
  }, [router]);

  return <main className="loading">{message}</main>;
}
