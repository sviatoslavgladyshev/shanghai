export type RuntimeConfig = {
  environment: "dev_preview" | "production";
  authMode: "cognito";
  apiBaseUrl: string;
  cognitoUserPoolId: string;
  cognitoHostedUiDomain: string;
  cognitoIssuer: string;
  cognitoWebClientId: string;
  socialProviders: Array<"Google" | "Apple">;
  googleClientId?: string;
  appleClientId?: string;
  vapidPublicKey?: string;
};

let current: RuntimeConfig | undefined;

export async function loadRuntimeConfig(): Promise<RuntimeConfig> {
  if (current) return current;
  const response = await fetch("/runtime-config.json", { cache: "no-store" });
  if (!response.ok) {
    throw new Error(`Runtime configuration is unavailable (${response.status})`);
  }
  current = validateRuntimeConfig(await response.json());
  return current;
}

export function validateRuntimeConfig(value: unknown): RuntimeConfig {
  if (!value || typeof value !== "object") {
    throw new Error("Runtime configuration is invalid");
  }
  const config = value as Record<string, unknown>;
  const required = [
    "environment", "authMode", "apiBaseUrl", "cognitoUserPoolId",
    "cognitoHostedUiDomain", "cognitoIssuer",
    "cognitoWebClientId"
  ] as const;
  for (const field of required) {
    if (typeof config[field] !== "string" || !config[field]) {
      throw new Error(`Runtime configuration field is required: ${field}`);
    }
  }
  if (!Array.isArray(config.socialProviders) ||
      config.socialProviders.some(value => value !== "Google" && value !== "Apple")) {
    throw new Error("Runtime configuration socialProviders is invalid");
  }
  if (config.environment !== "dev_preview" && config.environment !== "production") {
    throw new Error("Runtime configuration environment is invalid");
  }
  if (config.authMode !== "cognito") {
    throw new Error("Only real Cognito authentication is supported");
  }
  if (config.googleClientId != null && typeof config.googleClientId !== "string") {
    throw new Error("Runtime configuration googleClientId is invalid");
  }
  if (config.appleClientId != null && typeof config.appleClientId !== "string") {
    throw new Error("Runtime configuration appleClientId is invalid");
  }
  const hostedUi = new URL(String(config.cognitoHostedUiDomain));
  const issuer = new URL(String(config.cognitoIssuer));
  if (!hostedUi.hostname.endsWith(".auth.ap-east-1.amazoncognito.com")) {
    throw new Error("Cognito hosted UI domain is invalid");
  }
  if (issuer.hostname !== "cognito-idp.ap-east-1.amazonaws.com") {
    throw new Error("Cognito issuer is invalid");
  }
  return config as RuntimeConfig;
}

export function runtimeConfig(): RuntimeConfig {
  if (!current) throw new Error("Runtime configuration has not loaded");
  return current;
}
