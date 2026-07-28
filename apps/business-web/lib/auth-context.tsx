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
} from "aws-amplify/auth";
import { useRouter } from "next/navigation";
import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import { challengeForStep, normalizeEmail, safeReturnTo } from "./auth-utils";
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
import {
  clearStoredAuthTokens,
  decodeJwtPayload,
  readStoredAuthTokens,
  refreshStoredAuthTokens,
  saveStoredAuthTokens,
} from "./token-store";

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
  signIn(email: string, password: string, returnTo?: string): Promise<void>;
  signUp(email: string, password: string): Promise<void>;
  confirmSignUp(code: string): Promise<void>;
  resendConfirmationCode(): Promise<void>;
  beginPasswordReset(email: string): Promise<void>;
  confirmPasswordReset(code: string, password: string): Promise<void>;
  completeChallenge(response: string): Promise<void>;
  signOut(): Promise<void>;
  refreshSession(): Promise<void>;
  socialSignIn(provider: "Google" | "Apple", returnTo?: string): Promise<void>;
};

const AuthContext = createContext<AuthContextValue | null>(null);
const authEmailKey = "ateno.auth.email";
const returnToKey = "ateno.auth.returnTo";
const challengeKey = "ateno.auth.challenge";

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
        stored = await refreshStoredAuthTokens(config.cognitoIssuer);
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
    } catch {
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
    if (step === "CONFIRM_SIGN_UP") return router.push("/verify-email");
    if (step === "RESET_PASSWORD") return router.push("/forgot-password");
    const challenge = challengeForStep(step);
    if (challenge) {
      sessionStorage.setItem(challengeKey, challenge);
      return router.push("/auth/challenge");
    }
    throw new Error(`Неподдерживаемый этап Cognito: ${step}`);
  }, [finish, router]);

  const value = useMemo<AuthContextValue>(() => ({
    user, session,
    accessToken,
    isAuthenticated: Boolean(user && accessToken),
    isLoading,
    confirmationStage,
    socialProviders: config.socialProviders,
    async signIn(email, password, returnTo) {
      if (config.authMode === "mock") {
        if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
        await finish();
        return;
      }
      const normalized = normalizeEmail(email);
      if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
      clearStoredAuthTokens();
      const result = await amplifySignIn({ username: normalized, password });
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
      if (result.nextStep.signUpStep === "CONFIRM_SIGN_UP") router.push("/verify-email");
      else if (result.nextStep.signUpStep === "DONE") router.push("/sign-in");
      else throw new Error(`Неподдерживаемый этап регистрации: ${result.nextStep.signUpStep}`);
    },
    async confirmSignUp(code) {
      if (config.authMode === "mock") {
        throw new Error("Подтверждение недоступно в UI preview (authMode=mock).");
      }
      const username = sessionStorage.getItem(authEmailKey);
      if (!username) throw new Error("Адрес email не найден. Начните регистрацию заново.");
      setConfirmationStage("verifying");
      const confirmation = await amplifyConfirmSignUp({
        username, confirmationCode: code,
      });
      if (confirmation.nextStep.signUpStep !== "COMPLETE_AUTO_SIGN_IN") {
        setConfirmationStage("idle");
        throw new Error(
          "Автоматический вход недоступен. Подтверждение выполнено; войдите вручную.",
        );
      }
      setConfirmationStage("signing-in");
      const result = await autoSignIn();
      if (result.nextStep.signInStep !== "DONE") {
        setConfirmationStage("idle");
        throw new Error(
          `Автоматический вход требует дополнительного шага: ${result.nextStep.signInStep}`,
        );
      }
      const nextSession = await fetchAuthSession();
      if (!nextSession.tokens?.accessToken) {
        setConfirmationStage("idle");
        throw new Error("Cognito не создал сессию с access token.");
      }
      setConfirmationStage("loading-workspace");
      clearStoredAuthTokens();
      await finish();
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
      router.push("/reset-password");
    },
    async confirmPasswordReset(code, password) {
      if (config.authMode === "mock") {
        throw new Error("Сброс пароля недоступен в UI preview (authMode=mock).");
      }
      const username = sessionStorage.getItem(authEmailKey);
      if (!username) throw new Error("Адрес email не найден. Начните восстановление заново.");
      await amplifyConfirmResetPassword({ username, confirmationCode: code, newPassword: password });
      router.replace("/sign-in?reset=1");
    },
    async completeChallenge(response) {
      if (config.authMode === "mock") {
        await finish();
        return;
      }
      const result = await amplifyConfirmSignIn({ challengeResponse: response });
      await handleSignInStep(
        result.nextStep.signInStep,
        sessionStorage.getItem(authEmailKey) ?? "",
      );
    },
    async signOut() {
      invalidateAuthenticatedRequests();
      clearStoredAuthTokens();
      if (config.authMode !== "mock") {
        try { await amplifySignOut(); } catch { /* ignore */ }
      }
      setUser(null); setSession(null); setAccessToken("");
      sessionStorage.removeItem(challengeKey);
      router.replace("/sign-in");
    },
    async socialSignIn(provider, returnTo) {
      if (config.authMode === "mock") {
        if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));
        await finish();
        return;
      }
      if (!config.socialProviders.includes(provider)) {
        throw new Error(`${provider} не настроен для этого окружения.`);
      }
      if (returnTo) sessionStorage.setItem(returnToKey, safeReturnTo(returnTo));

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
  return typeof window === "undefined" ? "" : sessionStorage.getItem(authEmailKey) ?? "";
}
export function pendingChallenge() {
  return typeof window === "undefined" ? null : sessionStorage.getItem(challengeKey);
}
export function rememberReturnTo(path: string) {
  if (typeof window !== "undefined") {
    sessionStorage.setItem(returnToKey, safeReturnTo(path));
  }
}
