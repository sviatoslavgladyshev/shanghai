import { fetchAuthSession } from "aws-amplify/auth";
import { isNetworkError, isUnrecoverableAuthError } from "./auth-utils";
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

function authRequiredError(_cause?: unknown): Error {
  clearStoredAuthTokens();
  invalidateAuthenticatedRequests();
  return new Error("AUTH_REQUIRED: Session expired. Please sign in again.");
}

async function accessToken(forceRefresh = false) {
  try {
    const stored = readStoredAuthTokens();
    if (stored) {
      const stillFresh = stored.expiresAt > Date.now() + 60_000;
      if (!forceRefresh && stillFresh) {
        return stored.accessToken;
      }

      // Near expiry / forced refresh: try refresh, but never wipe the session
      // just because the device is offline.
      try {
        const issuer = runtimeConfig().cognitoIssuer;
        const refreshed = await refreshStoredAuthTokens(issuer);
        if (refreshed?.accessToken) return refreshed.accessToken;
      } catch (error) {
        if (isNetworkError(error) || (typeof navigator !== "undefined" && !navigator.onLine)) {
          // Keep serving the existing access token while offline.
          if (stored.accessToken) return stored.accessToken;
          throw error;
        }
        if (isUnrecoverableAuthError(error)) {
          clearStoredAuthTokens();
          throw authRequiredError(error);
        }
        // Soft failure: still try the current access token before giving up.
        if (stored.accessToken) return stored.accessToken;
      }

      // Refresh returned null (no refresh token / non-OK) without throwing.
      // Prefer the existing access token over logging the user out offline.
      if (stored.accessToken) {
        if (!forceRefresh) return stored.accessToken;
        if (typeof navigator !== "undefined" && !navigator.onLine) {
          return stored.accessToken;
        }
      }
    }

    const session = await fetchAuthSession(forceRefresh ? { forceRefresh: true } : undefined);
    let token = session.tokens?.accessToken?.toString();
    // Amplify can report an empty session after idle expiry — force-refresh once.
    if (!token && !forceRefresh) {
      try {
        const refreshed = await fetchAuthSession({ forceRefresh: true });
        token = refreshed.tokens?.accessToken?.toString();
      } catch (error) {
        if (isNetworkError(error)) throw error;
        throw error;
      }
    }
    if (!token) {
      // Only treat as dead session when we are online and truly have no token.
      if (typeof navigator !== "undefined" && !navigator.onLine) {
        throw new TypeError("Failed to fetch");
      }
      throw authRequiredError();
    }
    return token;
  } catch (error) {
    if (error instanceof Error && error.message.startsWith("AUTH_REQUIRED:")) throw error;
    if (isNetworkError(error)) throw error;
    if (isUnrecoverableAuthError(error)) throw authRequiredError(error);
    throw error;
  }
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
  if (response.status === 401) {
    // Only force-refresh when online — offline 401s shouldn't clear the session.
    if (typeof navigator === "undefined" || navigator.onLine) {
      response = await execute(true);
    }
  }
  if (generation !== sessionGeneration) {
    throw new Error("AUTH_SESSION_CHANGED: response discarded.");
  }
  return response;
}
