import { cognitoUserPoolsTokenProvider } from "aws-amplify/auth/cognito";
import { defaultStorage, sessionStorage as amplifySessionStorage } from "aws-amplify/utils";
import { normalizeEmail } from "./auth-utils";
import { setTokenStoreBackend } from "./token-store";

const REMEMBER_ME_KEY = "ateno.auth.rememberMe";
const REMEMBERED_EMAIL_KEY = "ateno.auth.rememberedEmail";

function canUseLocalStorage(): boolean {
  try {
    return typeof localStorage !== "undefined";
  } catch {
    return false;
  }
}

/** Default on — business operators usually want to stay signed in on work devices. */
export function readRememberMePreference(): boolean {
  if (!canUseLocalStorage()) return true;
  try {
    const raw = localStorage.getItem(REMEMBER_ME_KEY);
    if (raw === null) return true;
    return raw === "1";
  } catch {
    return true;
  }
}

export function writeRememberMePreference(remember: boolean): void {
  if (!canUseLocalStorage()) return;
  try {
    localStorage.setItem(REMEMBER_ME_KEY, remember ? "1" : "0");
  } catch {
    /* ignore */
  }
}

export function readRememberedEmail(): string {
  if (!canUseLocalStorage()) return "";
  try {
    return localStorage.getItem(REMEMBERED_EMAIL_KEY) ?? "";
  } catch {
    return "";
  }
}

export function writeRememberedEmail(email: string): void {
  if (!canUseLocalStorage()) return;
  const normalized = normalizeEmail(email);
  if (!normalized) return;
  try {
    localStorage.setItem(REMEMBERED_EMAIL_KEY, normalized);
  } catch {
    /* ignore */
  }
}

export function clearRememberedEmail(): void {
  if (!canUseLocalStorage()) return;
  try {
    localStorage.removeItem(REMEMBERED_EMAIL_KEY);
  } catch {
    /* ignore */
  }
}

/**
 * Wire Amplify + social token storage to localStorage (persist across browser
 * restarts) or sessionStorage (cleared when the tab/window closes).
 */
export function applyAuthPersistence(rememberMe: boolean): void {
  writeRememberMePreference(rememberMe);
  setTokenStoreBackend(rememberMe ? "local" : "session");
  cognitoUserPoolsTokenProvider.setKeyValueStorage(
    rememberMe ? defaultStorage : amplifySessionStorage,
  );
}

/** Persist or clear the remembered email after a successful password sign-in. */
export function commitRememberedSignIn(email: string, rememberMe: boolean): void {
  applyAuthPersistence(rememberMe);
  if (rememberMe) writeRememberedEmail(email);
  else clearRememberedEmail();
}
