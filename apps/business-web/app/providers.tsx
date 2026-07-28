"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { loadRuntimeConfig, type RuntimeConfig } from "@/lib/runtime-config";
import { CognitoAuthProvider } from "@/lib/auth-context";
import { BusinessProvider } from "@/lib/business-context";
import { ThemeProvider } from "@/lib/theme";
import { PortalApiError } from "@/lib/api";
import { AppBootLoader } from "@/components/loading/app-boot-loader";

export function Providers({ children }: { children: React.ReactNode }) {
  const [config, setConfig] = useState<RuntimeConfig>();
  const [configurationError, setConfigurationError] = useState("");
  const [reloadKey, setReloadKey] = useState(0);
  const [queryClient] = useState(
    () =>
      new QueryClient({
        defaultOptions: {
          queries: {
            staleTime: 15_000,
            retry: (count, error) =>
              !(error instanceof PortalApiError && error.status >= 400 && error.status < 500) &&
              count < 1,
            refetchOnWindowFocus: true,
          },
        },
      }),
  );

  useEffect(() => {
    let cancelled = false;
    setConfigurationError("");
    setConfig(undefined);
    loadRuntimeConfig()
      .then((next) => {
        if (!cancelled) setConfig(next);
      })
      .catch((error: unknown) => {
        if (!cancelled) {
          setConfigurationError(
            error instanceof Error ? error.message : String(error),
          );
        }
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  if (configurationError) {
    return (
      <AppBootLoader
        active={false}
        error={configurationError || "Проверьте соединение и повторите попытку."}
        onRetry={() => setReloadKey((value) => value + 1)}
      />
    );
  }

  if (!config) {
    return <AppBootLoader active label="Подготавливаем рабочее пространство…" />;
  }

  return (
    <ThemeProvider>
      <CognitoAuthProvider config={config}>
        <QueryClientProvider client={queryClient}>
          <BusinessProvider>{children}</BusinessProvider>
        </QueryClientProvider>
      </CognitoAuthProvider>
    </ThemeProvider>
  );
}
