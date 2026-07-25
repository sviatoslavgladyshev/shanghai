"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { loadRuntimeConfig, type RuntimeConfig } from "@/lib/runtime-config";
import { CognitoAuthProvider } from "@/lib/auth-context";
import { BusinessProvider } from "@/lib/business-context";
import { ThemeProvider } from "@/lib/theme";
import { PortalApiError } from "@/lib/api";

export function Providers({ children }: { children: React.ReactNode }) {
  const [config, setConfig] = useState<RuntimeConfig>();
  const [configurationError, setConfigurationError] = useState("");
  const [queryClient] = useState(
    () =>
      new QueryClient({
        defaultOptions: {
          queries: { staleTime: 15_000, retry: (count,error) =>
            !(error instanceof PortalApiError && error.status >= 400 && error.status < 500) && count < 1,
            refetchOnWindowFocus: true },
        },
      }),
  );
  useEffect(() => {
    loadRuntimeConfig().then(setConfig).catch((error: unknown) => {
      setConfigurationError(error instanceof Error ? error.message : String(error));
    });
  }, []);

  if (configurationError) {
    return <main className="configuration-error">Ошибка конфигурации: {configurationError}</main>;
  }
  if (!config) return <main className="configuration-loading">Загрузка…</main>;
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
