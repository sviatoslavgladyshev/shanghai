const STORAGE_KEY = "ateno.cognito.socialTokens";

export type StoredAuthTokens = {
  accessToken: string;
  idToken: string;
  refreshToken?: string;
  expiresAt: number;
  clientId: string;
};

type TokenStoreBackend = "local" | "session";

let tokenStoreBackend: TokenStoreBackend = "local";

export function setTokenStoreBackend(backend: TokenStoreBackend): void {
  tokenStoreBackend = backend;
}

function browserStorage(backend: TokenStoreBackend): Storage | null {
  if (typeof window === "undefined") return null;
  try {
    return backend === "local" ? window.localStorage : window.sessionStorage;
  } catch {
    return null;
  }
}

function readFrom(backend: TokenStoreBackend): StoredAuthTokens | null {
  const storage = browserStorage(backend);
  if (!storage) return null;
  try {
    const raw = storage.getItem(STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as StoredAuthTokens;
    if (!parsed.accessToken || !parsed.idToken || !parsed.clientId) return null;
    return parsed;
  } catch {
    return null;
  }
}

export function readStoredAuthTokens(): StoredAuthTokens | null {
  return (
    readFrom(tokenStoreBackend) ??
    readFrom(tokenStoreBackend === "local" ? "session" : "local")
  );
}

export function saveStoredAuthTokens(tokens: StoredAuthTokens): void {
  const storage = browserStorage(tokenStoreBackend);
  if (!storage) return;
  storage.setItem(STORAGE_KEY, JSON.stringify(tokens));
  const other = browserStorage(tokenStoreBackend === "local" ? "session" : "local");
  try {
    other?.removeItem(STORAGE_KEY);
  } catch {
    /* ignore */
  }
}

export function clearStoredAuthTokens(): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.removeItem(STORAGE_KEY);
    window.sessionStorage.removeItem(STORAGE_KEY);
  } catch {
    /* ignore storage access failures */
  }
}

function cognitoIdpEndpoint(issuer: string): string {
  const host = new URL(issuer).hostname;
  return `https://${host}/`;
}

export { cognitoIdpEndpoint };

/** Permanently deletes the Cognito user for the given access token. */
export async function deleteUserWithAccessToken(
  issuer: string,
  accessToken: string,
): Promise<void> {
  const response = await fetch(cognitoIdpEndpoint(issuer), {
    method: "POST",
    headers: {
      "content-type": "application/x-amz-json-1.1",
      "x-amz-target": "AWSCognitoIdentityProviderService.DeleteUser",
    },
    body: JSON.stringify({ AccessToken: accessToken }),
  });
  if (response.ok) return;
  let message = "Could not delete account.";
  try {
    const body = (await response.json()) as { message?: string };
    if (body.message?.trim()) message = body.message.trim();
  } catch {
    /* ignore */
  }
  throw new Error(message);
}

export async function refreshStoredAuthTokens(
  issuer: string,
): Promise<StoredAuthTokens | null> {
  const current = readStoredAuthTokens();
  if (!current?.refreshToken) return null;

  let response: Response;
  try {
    response = await fetch(cognitoIdpEndpoint(issuer), {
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
  } catch (error) {
    // Offline / DNS / etc — keep tokens so the user stays signed in.
    throw error;
  }

  if (!response.ok) {
    // Real Cognito rejection of the refresh token.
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
