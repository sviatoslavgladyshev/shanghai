"use client";

export type RuntimeConfig = {
  environment?: "dev_preview" | "production";
  authMode?: "cognito" | "mock";
  apiBaseUrl: string;
  cognitoUserPoolId: string;
  cognitoHostedUiDomain: string;
  cognitoIssuer: string;
  cognitoAdminClientId: string;
};

export const DEPLOYED_ADMIN_CONFIG = {
  apiBaseUrl: "https://d25ignn68vj6do.cloudfront.net",
  cognitoUserPoolId: "ap-east-1_8ucf69Kkb",
  cognitoIssuer: "https://cognito-idp.ap-east-1.amazonaws.com/ap-east-1_8ucf69Kkb",
  cognitoAdminClientId: "3o7q2v01pnglb7p3jpsnb6adih",
} as const;

let cached: Promise<RuntimeConfig> | undefined;

export function runtimeConfig() {
  cached ??= fetch("/runtime-config.json", { cache: "no-store" }).then(async (response) => {
    if (!response.ok) throw new Error("Platform admin runtime configuration is unavailable.");
    return validateRuntimeConfig(await response.json());
  });
  return cached;
}

export function validateRuntimeConfig(value: unknown): RuntimeConfig {
  if (!value || typeof value !== "object") {
    throw new Error("Invalid platform admin runtime configuration.");
  }
  const c = value as Record<string, unknown>;
  for (const key of [
    "apiBaseUrl",
    "cognitoUserPoolId",
    "cognitoHostedUiDomain",
    "cognitoIssuer",
    "cognitoAdminClientId",
  ]) {
    if (typeof c[key] !== "string" || !c[key]) {
      throw new Error(`Missing runtime configuration: ${key}`);
    }
  }

  const environment =
    c.environment === "dev_preview" || c.environment === "production"
      ? c.environment
      : "production";
  const authMode = c.authMode === "mock" || c.authMode === "cognito" ? c.authMode : "cognito";

  if (authMode === "mock" && environment !== "dev_preview") {
    throw new Error("Mock authentication is only allowed when environment is dev_preview");
  }
  if (environment === "production" && authMode !== "cognito") {
    throw new Error("Only real Cognito authentication is supported");
  }
  if ("cognitoWebClientId" in c) {
    throw new Error("Business web client must not configure the admin portal.");
  }

  if (authMode === "mock") {
    return {
      environment,
      authMode,
      apiBaseUrl: String(c.apiBaseUrl),
      cognitoUserPoolId: String(c.cognitoUserPoolId),
      cognitoHostedUiDomain: String(c.cognitoHostedUiDomain),
      cognitoIssuer: String(c.cognitoIssuer),
      cognitoAdminClientId: String(c.cognitoAdminClientId),
    };
  }

  if (!new URL(String(c.cognitoHostedUiDomain)).hostname.includes(".auth.")) {
    throw new Error("Invalid Cognito hosted UI domain.");
  }
  if (!new URL(String(c.cognitoIssuer)).hostname.startsWith("cognito-idp.")) {
    throw new Error("Invalid Cognito issuer.");
  }
  for (const [key, expected] of Object.entries(DEPLOYED_ADMIN_CONFIG)) {
    if (c[key] !== expected) {
      throw new Error(`Unexpected platform admin configuration: ${key}`);
    }
  }
  return {
    environment,
    authMode,
    ...(c as Omit<RuntimeConfig, "environment" | "authMode">),
  };
}

/** Test helper */
export function __resetRuntimeConfigCacheForTests() {
  cached = undefined;
}
