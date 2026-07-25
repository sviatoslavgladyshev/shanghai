const STORAGE_KEY = "ateno.cognito.socialTokens";

export type StoredAuthTokens = {
  accessToken: string;
  idToken: string;
  refreshToken?: string;
  expiresAt: number;
  clientId: string;
};

export function readStoredAuthTokens(): StoredAuthTokens | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as StoredAuthTokens;
    if (!parsed.accessToken || !parsed.idToken || !parsed.clientId) return null;
    return parsed;
  } catch {
    return null;
  }
}

export function saveStoredAuthTokens(tokens: StoredAuthTokens): void {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(tokens));
}

export function clearStoredAuthTokens(): void {
  localStorage.removeItem(STORAGE_KEY);
}

function cognitoIdpEndpoint(issuer: string): string {
  const host = new URL(issuer).hostname;
  return `https://${host}/`;
}

export async function refreshStoredAuthTokens(
  issuer: string,
): Promise<StoredAuthTokens | null> {
  const current = readStoredAuthTokens();
  if (!current?.refreshToken) return null;

  const response = await fetch(cognitoIdpEndpoint(issuer), {
    method: "POST",
    headers: {
      "content-type": "application/x-amz-json-1.1",
      "x-amz-target": "AWSCognitoIdentityProviderService.InitiateAuth",
    },
    body: JSON.stringify({
      AuthFlow: "REFRESH_TOKEN_AUTH",
      ClientId: current.clientId,
      AuthParameters: { REFRESH_TOKEN: current.refreshToken },
    }),
  });

  if (!response.ok) {
    clearStoredAuthTokens();
    return null;
  }

  const body = await response.json() as {
    AuthenticationResult?: {
      AccessToken?: string;
      IdToken?: string;
      ExpiresIn?: number;
    };
  };
  const result = body.AuthenticationResult;
  if (!result?.AccessToken || !result.IdToken) {
    clearStoredAuthTokens();
    return null;
  }

  const next: StoredAuthTokens = {
    accessToken: result.AccessToken,
    idToken: result.IdToken,
    refreshToken: current.refreshToken,
    clientId: current.clientId,
    expiresAt: Date.now() + (result.ExpiresIn ?? 900) * 1000,
  };
  saveStoredAuthTokens(next);
  return next;
}

export function decodeJwtPayload(token: string): Record<string, unknown> {
  const parts = token.split(".");
  if (parts.length < 2) return {};
  const normalized = parts[1].replace(/-/g, "+").replace(/_/g, "/");
  const padded = normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "=");
  try {
    return JSON.parse(atob(padded)) as Record<string, unknown>;
  } catch {
    return {};
  }
}
