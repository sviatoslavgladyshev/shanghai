import { fetchAuthSession } from "aws-amplify/auth";
import {
  clearStoredAuthTokens,
  readStoredAuthTokens,
  refreshStoredAuthTokens,
} from "./token-store";
import { runtimeConfig } from "./runtime-config";

let authReady: Promise<void> = Promise.resolve();
let resolveAuthReady: (() => void) | undefined;
let sessionGeneration = 0;

export function beginAuthInitialization() {
  authReady = new Promise<void>((resolve) => { resolveAuthReady = resolve; });
}

export function completeAuthInitialization() {
  resolveAuthReady?.();
  resolveAuthReady = undefined;
}

export function invalidateAuthenticatedRequests() {
  sessionGeneration += 1;
}

async function accessToken(forceRefresh = false) {
  const stored = readStoredAuthTokens();
  if (stored) {
    if (!forceRefresh && stored.expiresAt > Date.now() + 60_000) {
      return stored.accessToken;
    }
    try {
      const issuer = runtimeConfig().cognitoIssuer;
      const refreshed = await refreshStoredAuthTokens(issuer);
      if (refreshed?.accessToken) return refreshed.accessToken;
    } catch {
      clearStoredAuthTokens();
    }
  }

  const session = await fetchAuthSession(forceRefresh ? { forceRefresh: true } : undefined);
  let token = session.tokens?.accessToken?.toString();
  // Amplify can report an empty session after idle expiry — force-refresh once.
  if (!token && !forceRefresh) {
    const refreshed = await fetchAuthSession({ forceRefresh: true });
    token = refreshed.tokens?.accessToken?.toString();
  }
  if (!token) throw new Error("AUTH_REQUIRED: Cognito access token is unavailable.");
  return token;
}

export async function authenticatedFetch(
  input: RequestInfo | URL,
  init: RequestInit = {},
): Promise<Response> {
  await authReady;
  const generation = sessionGeneration;
  const execute = async (forceRefresh: boolean) => {
    const token = await accessToken(forceRefresh);
    if (generation !== sessionGeneration) {
      throw new Error("AUTH_SESSION_CHANGED: request cancelled.");
    }
    const headers = new Headers(init.headers);
    headers.set("authorization", `Bearer ${token}`);
    return fetch(input, { ...init, headers });
  };
  let response = await execute(false);
  if (response.status === 401) response = await execute(true);
  if (generation !== sessionGeneration) {
    throw new Error("AUTH_SESSION_CHANGED: response discarded.");
  }
  return response;
}
