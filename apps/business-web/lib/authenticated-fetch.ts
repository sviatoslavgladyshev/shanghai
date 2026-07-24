import { fetchAuthSession } from "aws-amplify/auth";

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
  const session = await fetchAuthSession(forceRefresh ? { forceRefresh: true } : undefined);
  const token = session.tokens?.accessToken?.toString();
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
