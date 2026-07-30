"use client";

import { Amplify } from "aws-amplify";
import {
  autoSignIn,
  confirmResetPassword as amplifyConfirmResetPassword,
  confirmSignIn as amplifyConfirmSignIn,
  confirmSignUp as amplifyConfirmSignUp,
  fetchAuthSession,
  getCurrentUser,
  resetPassword as amplifyResetPassword,
  resendSignUpCode,
  signIn as amplifySignIn,
  signOut as amplifySignOut,
  signUp as amplifySignUp,
  deleteUser as amplifyDeleteUser,
} from "aws-amplify/auth";
import { useRouter } from "next/navigation";
import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import {
  challengeForStep,
  isAlreadyConfirmedSignUpError,
  isNetworkError,
  normalizeEmail,
  safeReturnTo,
} from "./auth-utils";
import {
  applyAuthPersistence,
  commitRememberedSignIn,
  readRememberedEmail,
  readRememberMePreference,
  writeRememberMePreference,
} from "./auth-persistence";
import {
  beginAuthInitialization, completeAuthInitialization,
  invalidateAuthenticatedRequests,
} from "./authenticated-fetch";
import {
  exchangeSocialToken,
  requestAppleIdToken,
  requestGoogleIdToken,
} from "./native-social";
import type { RuntimeConfig } from "./runtime-config";
import { resolvePostAuthDestination } from "./post-auth";
import { apiFetch } from "./api";
import {
  clearStoredAuthTokens,
  decodeJwtPayload,
  deleteUserWithAccessToken,
  readStoredAuthTokens,
  refreshStoredAuthTokens,
  saveStoredAuthTokens,
} from "./token-store";
import { writePersistedBusinessId } from "./business-context";

type AmplifyUser = Awaited<ReturnType<typeof getCurrentUser>>;
type AmplifySession = Awaited<ReturnType<typeof fetchAuthSession>>;

type AuthContextValue = {
  user: AmplifyUser | null;
  session: AmplifySession | null;
  accessToken: string;
  isAuthenticated: boolean;
  isLoading: boolean;
  confirmationStage: "idle" | "verifying" | "signing-in" | "loading-workspace";
  socialProviders: Array<"Google" | "Apple">;
  signIn(
    email: string,
    password: string,
    returnTo?: string,
    rememberMe?: boolean,
  ): Promise<void>;
  signUp(email: string, password: string): Promise<void>;
  confirmSignUp(code: string): Promise<void>;
  resendConfirmationCode(): Promise<void>;
  beginPasswordReset(email: string): Promise<void>;
  confirmPasswordReset(code: string, password: string): Promise<void>;
  completeChallenge(response: string): Promise<void>;
  signOut(): Promise<void>;
  deleteAccount(): Promise<void>;
  refreshSession(): Promise<void>;
  socialSignIn(
    provider: "Google" | "Apple",
    returnTo?: string,
    rememberMe?: boolean,
  ): Promise<void>;
};

const AuthContext = createContext<AuthContextValue | null>(null);
const authEmailKey = "ateno.auth.email";
const authPendingPasswordKey = "ateno.auth.pendingPassword";
const returnToKey = "ateno.auth.returnTo";
const challengeKey = "ateno.auth.challenge";

function storePendingPassword(password: string) {
  sessionStorage.setItem(authPendingPasswordKey, password);
}

function peekPendingPassword() {
  return sessionStorage.getItem(authPendingPasswordKey);
}

function clearPendingPassword() {
  sessionStorage.removeItem(authPendingPasswordKey);
}

function userFromIdToken(idToken: string): AmplifyUser {
  const payload = decodeJwtPayload(idToken);
  const username = String(payload["cognito:username"] ?? payload.email ?? payload.sub ?? "user");
  const userId = String(payload.sub ?? username);
  return {
    username,
    userId,
    signInDetails: undefined,
  } as AmplifyUser;
}

function sessionFromStoredTokens(accessToken: string, idToken: string): AmplifySession {
  return {
    tokens: {
      accessToken: { toString: () => accessToken },
      idToken: { toString: () => idToken },
    },
  } as AmplifySession;
}

export function CognitoAuthProvider({ config, children }: {
  config: RuntimeConfig; children: React.ReactNode;
}) {
  const router = useRouter();
  const [user, setUser] = useState<AuthContextValue["user"]>(null);
  const [session, setSession] = useState<AuthContextValue["session"]>(null);
  const [accessToken, setAccessToken] = useState("");
  const [isLoading, setLoading] = useState(true);
  const [confirmationStage, setConfirmationStage] =
    useState<AuthContextValue["confirmationStage"]>("idle");

  useEffect(() => {
    beginAuthInitialization();
    if (config.environment === "production" && config.authMode !== "cognito") {
      throw new Error("Production requires real Cognito authentication");
    }
    if (config.authMode === "mock") {
      return;
    }
    applyAuthPersistence(readRememberMePreference());
    Amplify.configure({
      Auth: { Cognito: {
        userPoolId: config.cognitoUserPoolId,
        userPoolClientId: config.cognitoWebClientId,
        loginWith: {
          email: true,
          oauth: {
            domain: new URL(config.cognitoHostedUiDomain).hostname,
            scopes: ["openid", "email", "profile"],
            redirectSignIn: [`${location.origin}/auth/callback`],
            redirectSignOut: [`${location.origin}/sign-in`],
            responseType: "code",
          },
        },
      } },
    });
  }, [config]);

  const refreshSession = useCallback(async () => {
    try {
      if (config.authMode === "mock") {
        const mockUser = {
          username: "preview-owner",
          userId: "00000000-0000-4000-8000-000000000001",
          signInDetails: undefined,
        } as AmplifyUser;
        const mockToken = "preview-mock-access-token";
        setUser(mockUser);
        setSession({
          tokens: {
            accessToken: { toString: () => mockToken },
            idToken: { toString: () => mockToken },
          },
        } as AmplifySession);
        setAccessToken(mockToken);
        return;
      }

      let stored = readStoredAuthTokens();
      if (stored && stored.expiresAt <= Date.now() + 60_000 && stored.refreshToken) {
        try {
          stored = (await refreshStoredAuthTokens(config.cognitoIssuer)) ?? stored;
        } catch (error) {
          // Stay signed in with the current token when offline.
          if (!isNetworkError(error) && !(typeof navigator !== "undefined" && !navigator.onLine)) {
            throw error;
          }
        }
      }
      if (stored?.accessToken && stored.idToken) {
        setUser(userFromIdToken(stored.idToken));
        setSession(sessionFromStoredTokens(stored.accessToken, stored.idToken));
        setAccessToken(stored.accessToken);
        return;
      }

      const [nextUser, nextSession] = await Promise.all([
        getCurrentUser(), fetchAuthSession(),
      ]);
      setUser(nextUser);
      setSession(nextSession);
      setAccessToken(nextSession.tokens?.accessToken?.toString() ?? "");
    } catch (error) {
      // Never wipe an existing in-memory session solely because the network dropped.
      if (isNetworkError(error) || (typeof navigator !== "undefined" && !navigator.onLine)) {
        const stored = readStoredAuthTokens();
        if (stored?.accessToken && stored.idToken) {
          setUser(userFromIdToken(stored.idToken));
          setSession(sessionFromStoredTokens(stored.accessToken, stored.idToken));
          setAccessToken(stored.accessToken);
          return;
        }
        return;
      }
      setUser(null);
      setSession(null);
      setAccessToken("");
    } finally {
      setLoading(false);
      completeAuthInitialization();
    }
  }, [config.authMode, config.cognitoIssuer]);
  useEffect(() => { void refreshSession(); }, [refreshSession]);

  const finish = useCallback(async () => {
    await refreshSession();
    const returnTo = await resolvePostAuthDestination(sessionStorage.getItem(returnToKey));
    sessionStorage.removeItem(returnToKey);
    sessionStorage.removeItem(challengeKey);
    router.replace(returnTo);
  }, [refreshSession, router]);

  const handleSignInStep = useCallback(async (step: string, email: string) => {
    if (step === "DONE") {
      clearStoredAuthTokens();
      return finish();
    }
    sessionStorage.setItem(authEmailKey, email);
    if (step === "CONFIRM_SIGN_UP") return router.push("/verify-email", { scroll: false });
    if (step === "RESET_PASSWORD") return router.push("/forgot-password", { scroll: false });
    const challenge = challengeForStep(step);
    if (challenge) {
      sessionStorage.setItem(challengeKey, challenge);
      return router.push("/auth/challenge", { scroll: false });
    }
    throw new Error("Не удалось продолжить вход. Попробуйте ещё раз.");
  }, [finish, router]);

  const value = useMemo<AuthContextValue>(() => ({
    user, session,
    accessToken,
    isAuthenticated: Boolean(user && accessToken),
    isLoading,
    confirmationStage,
    socialProviders: config.socialProviders,
    async signIn(email, password, returnTo, rememberMe = true) {
      if (config.authMode === "mock") {
        if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
        commitRememberedSignIn(email, rememberMe);
        await finish();
        return;
      }
      const normalized = normalizeEmail(email);
      if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
      applyAuthPersistence(rememberMe);
      clearStoredAuthTokens();
      const result = await amplifySignIn({ username: normalized, password });
      if (result.nextStep.signInStep === "DONE") {
        commitRememberedSignIn(normalized, rememberMe);
      } else {
        sessionStorage.setItem(authEmailKey, normalized);
        writeRememberMePreference(rememberMe);
      }
      await handleSignInStep(result.nextStep.signInStep, normalized);
    },
    async signUp(email, password) {
      if (config.authMode === "mock") {
        throw new Error("Регистрация недоступна в UI preview (authMode=mock).");
      }
      const normalized = normalizeEmail(email);
      const result = await amplifySignUp({
        username: normalized, password,
        options: {
          userAttributes: { email: normalized },
          autoSignIn: true,
        },
      });
      sessionStorage.setItem(authEmailKey, normalized);
      // Amplify autoSignIn often fails across navigations; keep password for
      // the verify → sign-in handoff in this tab only, then clear it.
      storePendingPassword(password);
      if (result.nextStep.signUpStep === "CONFIRM_SIGN_UP") {
        router.push("/verify-email", { scroll: false });
        return;
      }
      if (result.nextStep.signUpStep === "DONE") {
        setConfirmationStage("signing-in");
        try {
          applyAuthPersistence(readRememberMePreference());
          clearStoredAuthTokens();
          const signedIn = await amplifySignIn({
            username: normalized,
            password,
          });
          if (signedIn.nextStep.signInStep === "DONE") {
            commitRememberedSignIn(normalized, readRememberMePreference());
            clearPendingPassword();
            setConfirmationStage("loading-workspace");
            await finish();
            return;
          }
          await handleSignInStep(signedIn.nextStep.signInStep, normalized);
          clearPendingPassword();
          return;
        } catch {
          clearPendingPassword();
          setConfirmationStage("idle");
          router.push("/sign-in", { scroll: false });
          return;
        }
      }
      clearPendingPassword();
      throw new Error("Не удалось завершить регистрацию. Попробуйте ещё раз.");
    },
    async confirmSignUp(code) {
      if (config.authMode === "mock") {
        throw new Error("Подтверждение недоступно в UI preview (authMode=mock).");
      }
      const username = sessionStorage.getItem(authEmailKey);
      if (!username) throw new Error("Адрес email не найден. Начните регистрацию заново.");
      const confirmationCode = code.replace(/\D/g, "");
      if (confirmationCode.length !== 6) {
        throw new Error("Введите шестизначный код подтверждения.");
      }

      const goToManualSignIn = () => {
        setConfirmationStage("idle");
        clearPendingPassword();
        const returnTo = sessionStorage.getItem(returnToKey);
        const qs = new URLSearchParams({ confirmed: "1", email: username });
        if (returnTo) qs.set("returnTo", returnTo);
        router.replace(`/sign-in?${qs.toString()}`, { scroll: false });
      };

      const finishWithPassword = async () => {
        const password = peekPendingPassword();
        if (!password) {
          goToManualSignIn();
          return;
        }
        setConfirmationStage("signing-in");
        applyAuthPersistence(readRememberMePreference());
        clearStoredAuthTokens();
        const result = await amplifySignIn({ username, password });
        if (result.nextStep.signInStep === "DONE") {
          commitRememberedSignIn(username, readRememberMePreference());
          clearPendingPassword();
          const nextSession = await fetchAuthSession();
          if (!nextSession.tokens?.accessToken) {
            goToManualSignIn();
            return;
          }
          setConfirmationStage("loading-workspace");
          clearStoredAuthTokens();
          await finish();
          return;
        }
        clearPendingPassword();
        await handleSignInStep(result.nextStep.signInStep, username);
      };

      setConfirmationStage("verifying");
      let confirmation: Awaited<ReturnType<typeof amplifyConfirmSignUp>>;
      try {
        confirmation = await amplifyConfirmSignUp({
          username,
          confirmationCode,
        });
      } catch (error) {
        // Account already confirmed — still try password sign-in from this session.
        if (isAlreadyConfirmedSignUpError(error)) {
          try {
            await finishWithPassword();
          } catch {
            goToManualSignIn();
          }
          return;
        }
        setConfirmationStage("idle");
        throw error;
      }

      if (confirmation.nextStep.signUpStep === "COMPLETE_AUTO_SIGN_IN") {
        setConfirmationStage("signing-in");
        try {
          const result = await autoSignIn();
          if (result.nextStep.signInStep === "DONE") {
            const nextSession = await fetchAuthSession();
            if (nextSession.tokens?.accessToken) {
              clearPendingPassword();
              setConfirmationStage("loading-workspace");
              clearStoredAuthTokens();
              await finish();
              return;
            }
          }
        } catch {
          // Fall through to password sign-in.
        }
      }

      try {
        await finishWithPassword();
      } catch {
        goToManualSignIn();
      }
    },
    async resendConfirmationCode() {
      if (config.authMode === "mock") return;
      const username = sessionStorage.getItem(authEmailKey);
      if (!username) throw new Error("Адрес email не найден. Начните регистрацию заново.");
      await resendSignUpCode({ username });
    },
    async beginPasswordReset(email) {
      if (config.authMode === "mock") {
        throw new Error("Сброс пароля недоступен в UI preview (authMode=mock).");
      }
      const username = normalizeEmail(email);
      sessionStorage.setItem(authEmailKey, username);
      await amplifyResetPassword({ username });
      router.push("/reset-password", { scroll: false });
    },
    async confirmPasswordReset(code, password) {
      if (config.authMode === "mock") {
        throw new Error("Сброс пароля недоступен в UI preview (authMode=mock).");
      }
      const username = sessionStorage.getItem(authEmailKey);
      if (!username) throw new Error("Адрес email не найден. Начните восстановление заново.");
      await amplifyConfirmResetPassword({ username, confirmationCode: code, newPassword: password });
      router.replace("/sign-in?reset=1", { scroll: false });
    },
    async completeChallenge(response) {
      if (config.authMode === "mock") {
        await finish();
        return;
      }
      const result = await amplifyConfirmSignIn({ challengeResponse: response });
      const email = sessionStorage.getItem(authEmailKey) ?? "";
      if (result.nextStep.signInStep === "DONE" && email) {
        commitRememberedSignIn(email, readRememberMePreference());
      }
      await handleSignInStep(result.nextStep.signInStep, email);
    },
    async signOut() {
      invalidateAuthenticatedRequests();
      clearStoredAuthTokens();
      clearPendingPassword();
      writePersistedBusinessId(undefined);
      if (config.authMode !== "mock") {
        try { await amplifySignOut(); } catch { /* ignore */ }
      }
      setUser(null); setSession(null); setAccessToken("");
      sessionStorage.removeItem(challengeKey);
      router.replace("/sign-in");
    },
    async deleteAccount() {
      if (config.authMode === "mock") {
        throw new Error("Удаление аккаунта недоступно в UI preview.");
      }
      let token = accessToken;
      if (!token) {
        try {
          const next = await fetchAuthSession();
          token = next.tokens?.accessToken?.toString() ?? "";
        } catch {
          token = "";
        }
      }
      if (!token) {
        token = readStoredAuthTokens()?.accessToken ?? "";
      }
      if (!token) {
        throw new Error("Нет активной сессии. Войдите снова.");
      }

      // Wipe portal data first so re-signup does not inherit businesses.
      await apiFetch("/me", { method: "DELETE" });

      try {
        await amplifyDeleteUser();
      } catch {
        await deleteUserWithAccessToken(config.cognitoIssuer, token);
      }

      invalidateAuthenticatedRequests();
      clearStoredAuthTokens();
      writePersistedBusinessId(undefined);
      try { await amplifySignOut(); } catch { /* ignore */ }
      setUser(null);
      setSession(null);
      setAccessToken("");
      sessionStorage.removeItem(challengeKey);
      sessionStorage.removeItem(authEmailKey);
      router.replace("/sign-in");
    },
    async socialSignIn(provider, returnTo, rememberMe = true) {
      if (config.authMode === "mock") {
        if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
        applyAuthPersistence(rememberMe);
        await finish();
        return;
      }
      if (!config.socialProviders.includes(provider)) {
        throw new Error(`${provider} не настроен для этого окружения.`);
      }
      if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
      applyAuthPersistence(rememberMe);

      if (provider === "Google") {
        if (!config.googleClientId) {
          throw new Error("Google client id is not configured.");
        }
        const google = await requestGoogleIdToken(config.googleClientId);
        const tokens = await exchangeSocialToken({
          apiBaseUrl: config.apiBaseUrl,
          provider: "google",
          idToken: google.idToken,
          clientId: config.cognitoWebClientId,
          fullName: google.fullName,
          nonce: google.nonce,
        });
        saveStoredAuthTokens({
          accessToken: tokens.accessToken,
          idToken: tokens.idToken,
          refreshToken: tokens.refreshToken,
          clientId: config.cognitoWebClientId,
          expiresAt: Date.now() + tokens.expiresIn * 1000,
        });
      } else {
        if (!config.appleClientId) {
          throw new Error("Apple client id is not configured.");
        }
        const apple = await requestAppleIdToken(config.appleClientId);
        const tokens = await exchangeSocialToken({
          apiBaseUrl: config.apiBaseUrl,
          provider: "apple",
          idToken: apple.idToken,
          clientId: config.cognitoWebClientId,
          fullName: apple.fullName,
          nonce: apple.nonce,
        });
        saveStoredAuthTokens({
          accessToken: tokens.accessToken,
          idToken: tokens.idToken,
          refreshToken: tokens.refreshToken,
          clientId: config.cognitoWebClientId,
          expiresAt: Date.now() + tokens.expiresIn * 1000,
        });
      }

      await finish();
    },
    refreshSession,
  }), [
    accessToken, config, confirmationStage, finish, handleSignInStep,
    isLoading, refreshSession, router, session, user,
  ]);

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) throw new Error("useAuth must be used inside CognitoAuthProvider");
  return context;
}

export function pendingAuthEmail() {
  if (typeof window === "undefined") return "";
  return sessionStorage.getItem(authEmailKey) ?? readRememberedEmail();
}

export function rememberAuthEmail(email: string) {
  if (typeof window === "undefined") return;
  const normalized = email.trim().toLowerCase();
  if (normalized) sessionStorage.setItem(authEmailKey, normalized);
}

export function pendingChallenge() {
  return typeof window === "undefined" ? null : sessionStorage.getItem(challengeKey);
}
export function rememberReturnTo(path: string) {
  if (typeof window !== "undefined") {
    sessionStorage.setItem(returnToKey, safeReturnTo(path));
  }
}
