"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import { loadRuntimeConfig, type RuntimeConfig } from "@/lib/runtime-config";
import { CognitoAuthProvider } from "@/lib/auth-context";
import { BusinessProvider } from "@/lib/business-context";
import { ThemeProvider } from "@/lib/theme";
import { PortalApiError } from "@/lib/api";
import { AppBootLoader } from "@/components/loading/app-boot-loader";
import { LocaleProvider, LocaleSync, useT } from "@/lib/i18n";

function BootError({
  message,
  onRetry,
}: {
  message: string;
  onRetry: () => void;
}) {
  const t = useT();
  return (
    <AppBootLoader
      active={false}
      error={message || t("common.checkConnection")}
      onRetry={onRetry}
    />
  );
}

function BootLoading() {
  const t = useT();
  return <AppBootLoader active label={t("shell.preparing")} />;
}

function ConfiguredProviders({
  config,
  children,
}: {
  config: RuntimeConfig;
  children: React.ReactNode;
}) {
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

  return (
    <CognitoAuthProvider config={config}>
      <QueryClientProvider client={queryClient}>
        <BusinessProvider>
          <LocaleSync />
          {children}
        </BusinessProvider>
      </QueryClientProvider>
    </CognitoAuthProvider>
  );
}

export function Providers({ children }: { children: React.ReactNode }) {
  const [config, setConfig] = useState<RuntimeConfig>();
  const [configurationError, setConfigurationError] = useState("");
  const [reloadKey, setReloadKey] = useState(0);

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

  return (
    <LocaleProvider>
      <ThemeProvider>
        {configurationError ? (
          <BootError
            message={configurationError}
            onRetry={() => setReloadKey((value) => value + 1)}
          />
        ) : !config ? (
          <BootLoading />
        ) : (
          <ConfiguredProviders config={config}>{children}</ConfiguredProviders>
        )}
      </ThemeProvider>
    </LocaleProvider>
  );
}
