type GoogleCredentialResponse = { credential?: string };

type GoogleAccountsId = {
  initialize(config: {
    client_id: string;
    callback: (response: GoogleCredentialResponse) => void;
    auto_select?: boolean;
    cancel_on_tap_outside?: boolean;
    ux_mode?: "popup" | "redirect";
    nonce?: string;
  }): void;
  prompt(momentListener?: (notification: {
    isNotDisplayed(): boolean;
    isSkippedMoment(): boolean;
    isDismissedMoment(): boolean;
  }) => void): void;
  renderButton(
    parent: HTMLElement,
    options: { type?: string; theme?: string; size?: string; width?: number },
  ): void;
  cancel(): void;
};

type AppleSignInResponse = {
  authorization?: { id_token?: string; state?: string };
  user?: { name?: { firstName?: string; lastName?: string } };
};

declare global {
  interface Window {
    google?: { accounts: { id: GoogleAccountsId } };
    AppleID?: {
      auth: {
        init(config: {
          clientId: string;
          scope: string;
          redirectURI: string;
          usePopup: boolean;
          state?: string;
          nonce?: string;
        }): void;
        signIn(): Promise<AppleSignInResponse>;
      };
    };
  }
}

const APPLE_STATE_KEY = "ateno.apple.oauth.state";
const APPLE_NONCE_KEY = "ateno.apple.oauth.nonce";

function loadScript(src: string): Promise<void> {
  const existing = document.querySelector<HTMLScriptElement>(`script[src="${src}"]`);
  if (existing) {
    if (existing.dataset.loaded === "true") return Promise.resolve();
    return new Promise((resolve, reject) => {
      existing.addEventListener("load", () => resolve(), { once: true });
      existing.addEventListener("error", () => reject(new Error(`Failed to load ${src}`)), {
        once: true,
      });
    });
  }
  return new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = src;
    script.async = true;
    script.onload = () => {
      script.dataset.loaded = "true";
      resolve();
    };
    script.onerror = () => reject(new Error(`Failed to load ${src}`));
    document.head.appendChild(script);
  });
}

function randomOpaque(bytes = 16): string {
  const values = new Uint8Array(bytes);
  crypto.getRandomValues(values);
  return Array.from(values, (value) => value.toString(16).padStart(2, "0")).join("");
}

function googleFullNameFromIdToken(idToken: string): string | undefined {
  try {
    const parts = idToken.split(".");
    if (parts.length < 2) return undefined;
    const normalized = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "=");
    const payload = JSON.parse(atob(padded)) as {
      name?: unknown;
      given_name?: unknown;
      family_name?: unknown;
    };
    const given =
      typeof payload.given_name === "string" ? payload.given_name.trim() : "";
    const family =
      typeof payload.family_name === "string" ? payload.family_name.trim() : "";
    if (given && family) return `${given} ${family}`;
    const name = typeof payload.name === "string" ? payload.name.trim() : "";
    // Only treat space-separated full names as acquired; a single token is incomplete.
    if (name.includes(" ")) return name;
    if (given) return given;
    return name || undefined;
  } catch {
    return undefined;
  }
}

export async function requestGoogleIdToken(clientId: string): Promise<{
  idToken: string;
  fullName?: string;
  nonce?: string;
}> {
  if (!clientId) throw new Error("Google client id is not configured.");
  await loadScript("https://accounts.google.com/gsi/client");
  const googleId = window.google?.accounts.id;
  if (!googleId) throw new Error("Google Identity Services failed to load.");

  const nonce = randomOpaque();

  return new Promise<{ idToken: string; fullName?: string; nonce?: string }>((resolve, reject) => {
    let settled = false;
    const finish = (credential?: string, error?: Error) => {
      if (settled) return;
      settled = true;
      container.remove();
      googleId.cancel();
      if (credential) {
        resolve({
          idToken: credential,
          fullName: googleFullNameFromIdToken(credential),
          nonce,
        });
      } else reject(error ?? new Error("Вход через Google отменён."));
    };

    const container = document.createElement("div");
    container.setAttribute("aria-hidden", "true");
    container.style.cssText =
      "position:fixed;left:-10000px;top:0;width:1px;height:1px;overflow:hidden;";
    document.body.appendChild(container);

    googleId.initialize({
      client_id: clientId,
      auto_select: false,
      cancel_on_tap_outside: true,
      ux_mode: "popup",
      nonce,
      callback: (response) => {
        if (response.credential) finish(response.credential);
        else finish(undefined, new Error("Google не вернул identity token."));
      },
    });

    googleId.renderButton(container, {
      type: "standard",
      theme: "outline",
      size: "large",
      width: 280,
    });

    const button = container.querySelector<HTMLElement>("div[role='button'],div[tabindex]");
    if (button) {
      button.click();
    } else {
      googleId.prompt((notification) => {
        if (
          notification.isNotDisplayed() ||
          notification.isSkippedMoment() ||
          notification.isDismissedMoment()
        ) {
          finish(undefined, new Error("Не удалось открыть окно Google."));
        }
      });
    }

    window.setTimeout(() => {
      finish(undefined, new Error("Время ожидания входа через Google истекло."));
    }, 120_000);
  });
}

export async function requestAppleIdToken(clientId: string): Promise<{
  idToken: string;
  fullName?: string;
  nonce?: string;
}> {
  if (!clientId) throw new Error("Apple client id is not configured.");
  await loadScript(
    "https://appleid.cdn-apple.com/appleauth/static/jsapi/appleid/1/en_US/appleid.auth.js",
  );
  const apple = window.AppleID?.auth;
  if (!apple) throw new Error("Apple JS SDK failed to load.");

  const state = randomOpaque();
  const nonce = randomOpaque();
  sessionStorage.setItem(APPLE_STATE_KEY, state);
  sessionStorage.setItem(APPLE_NONCE_KEY, nonce);

  // Pass the raw nonce. Apple hashes it into the identity-token `nonce` claim.
  apple.init({
    clientId,
    scope: "name email",
    redirectURI: `${window.location.origin}/auth/callback`,
    usePopup: true,
    state,
    nonce,
  });

  const response = await apple.signIn();
  const expectedState = sessionStorage.getItem(APPLE_STATE_KEY);
  sessionStorage.removeItem(APPLE_STATE_KEY);
  if (response.authorization?.state && expectedState && response.authorization.state !== expectedState) {
    throw new Error("Apple sign-in state mismatch.");
  }

  const idToken = response.authorization?.id_token;
  if (!idToken) throw new Error("Apple не вернул identity token.");

  const first = response.user?.name?.firstName?.trim();
  const last = response.user?.name?.lastName?.trim();
  // Apple only returns the name on the first authorization. Both parts are required
  // to treat it as acquired; otherwise onboarding will ask.
  const fullName =
    first && last ? `${first} ${last}` : first || last || undefined;
  const storedNonce = sessionStorage.getItem(APPLE_NONCE_KEY) ?? undefined;
  sessionStorage.removeItem(APPLE_NONCE_KEY);
  return { idToken, fullName, nonce: storedNonce };
}

export async function exchangeSocialToken(input: {
  apiBaseUrl: string;
  provider: "google" | "apple";
  idToken: string;
  clientId: string;
  fullName?: string;
  nonce?: string;
}): Promise<{
  accessToken: string;
  idToken: string;
  refreshToken?: string;
  expiresIn: number;
}> {
  const base = input.apiBaseUrl.replace(/\/+$/, "");
  const url = base.endsWith("/api/v1")
    ? `${base}/auth/social`
    : `${base}/api/v1/auth/social`;

  const response = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      provider: input.provider,
      idToken: input.idToken,
      clientId: input.clientId,
      ...(input.fullName ? { fullName: input.fullName } : {}),
      ...(input.nonce ? { nonce: input.nonce } : {}),
    }),
  });

  const payload = await response.json().catch(() => ({})) as {
    data?: {
      accessToken?: string;
      idToken?: string;
      refreshToken?: string;
      expiresIn?: number;
    };
    error?: { code?: string; message?: string };
  };

  if (!response.ok) {
    const code = payload.error?.code;
    const message =
      payload.error?.message ?? `Social sign-in failed (${response.status}).`;
    const error = new Error(message) as Error & { code?: string; status?: number };
    error.code = code;
    error.status = response.status;
    error.name = code ?? "SocialSignInError";
    throw error;
  }

  const data = payload.data;
  if (!data?.accessToken || !data.idToken) {
    throw new Error("Social sign-in did not return session tokens.");
  }

  return {
    accessToken: data.accessToken,
    idToken: data.idToken,
    refreshToken: data.refreshToken,
    expiresIn: data.expiresIn ?? 900,
  };
}
