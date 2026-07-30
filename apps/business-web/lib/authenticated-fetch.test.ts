import { beforeEach, describe, expect, it, vi } from "vitest";

const { fetchAuthSession, readStoredAuthTokens, refreshStoredAuthTokens, clearStoredAuthTokens } =
  vi.hoisted(() => ({
    fetchAuthSession: vi.fn(),
    readStoredAuthTokens: vi.fn(),
    refreshStoredAuthTokens: vi.fn(),
    clearStoredAuthTokens: vi.fn(),
  }));

vi.mock("aws-amplify/auth", () => ({ fetchAuthSession }));
vi.mock("./token-store", () => ({
  readStoredAuthTokens,
  refreshStoredAuthTokens,
  clearStoredAuthTokens,
  saveStoredAuthTokens: vi.fn(),
}));
vi.mock("./runtime-config", () => ({
  runtimeConfig: () => ({
    cognitoIssuer: "https://cognito-idp.example.com/pool",
  }),
}));

import {
  authenticatedFetch,
  beginAuthInitialization,
  completeAuthInitialization,
  invalidateAuthenticatedRequests,
} from "./authenticated-fetch";

describe("authenticatedFetch", () => {
  beforeEach(() => {
    fetchAuthSession.mockReset();
    readStoredAuthTokens.mockReset();
    refreshStoredAuthTokens.mockReset();
    clearStoredAuthTokens.mockReset();
    readStoredAuthTokens.mockReturnValue(null);
    vi.stubGlobal("fetch", vi.fn());
    Object.defineProperty(navigator, "onLine", {
      configurable: true,
      get: () => true,
    });
    fetchAuthSession.mockResolvedValue({
      tokens: {
        accessToken: { toString: () => "access-token" },
        idToken: { toString: () => "id-token" },
      },
    });
  });

  it("uses the access token and preserves request data", async () => {
    vi.mocked(fetch).mockResolvedValue(new Response(null, { status: 200 }));
    await authenticatedFetch("https://api.test/bookings", {
      method: "POST",
      body: "body",
      headers: { "x-client": "portal" },
    });
    const [, init] = vi.mocked(fetch).mock.calls[0]!;
    const headers = new Headers(init?.headers);
    expect(headers.get("authorization")).toBe("Bearer access-token");
    expect(headers.get("authorization")).not.toContain("id-token");
    expect(headers.get("x-client")).toBe("portal");
    expect(init?.method).toBe("POST");
    expect(init?.body).toBe("body");
  });

  it("does not request before authentication initialization completes", async () => {
    beginAuthInitialization();
    vi.mocked(fetch).mockResolvedValue(new Response(null, { status: 200 }));
    const request = authenticatedFetch("https://api.test/bookings");
    await Promise.resolve();
    expect(fetch).not.toHaveBeenCalled();
    completeAuthInitialization();
    await request;
    expect(fetch).toHaveBeenCalledOnce();
  });

  it("never sends Bearer undefined", async () => {
    fetchAuthSession.mockResolvedValue({ tokens: {} });
    await expect(authenticatedFetch("https://api.test")).rejects.toThrow(
      "AUTH_REQUIRED",
    );
    expect(fetchAuthSession).toHaveBeenCalledTimes(2);
    expect(fetchAuthSession).toHaveBeenNthCalledWith(2, { forceRefresh: true });
    expect(fetch).not.toHaveBeenCalled();
  });

  it("force-refreshes Cognito session when access token is missing", async () => {
    fetchAuthSession
      .mockResolvedValueOnce({ tokens: {} })
      .mockResolvedValueOnce({
        tokens: {
          accessToken: { toString: () => "refreshed-token" },
        },
      });
    vi.mocked(fetch).mockResolvedValue(new Response(null, { status: 200 }));
    await authenticatedFetch("https://api.test");
    expect(fetchAuthSession).toHaveBeenNthCalledWith(2, { forceRefresh: true });
    const [, init] = vi.mocked(fetch).mock.calls[0]!;
    expect(new Headers(init?.headers).get("authorization")).toBe(
      "Bearer refreshed-token",
    );
  });

  it("refreshes once after 401 and retries at most once", async () => {
    vi.mocked(fetch)
      .mockResolvedValueOnce(new Response(null, { status: 401 }))
      .mockResolvedValueOnce(new Response(null, { status: 401 }));
    const response = await authenticatedFetch("https://api.test");
    expect(response.status).toBe(401);
    expect(fetch).toHaveBeenCalledTimes(2);
    expect(fetchAuthSession).toHaveBeenNthCalledWith(2, { forceRefresh: true });
  });

  it("discards requests after sign-out changes the session", async () => {
    vi.mocked(fetch).mockImplementation(async () => {
      invalidateAuthenticatedRequests();
      return new Response(null, { status: 200 });
    });
    await expect(authenticatedFetch("https://api.test")).rejects.toThrow(
      "AUTH_SESSION_CHANGED",
    );
  });

  it("keeps using a stored access token when offline refresh fails", async () => {
    readStoredAuthTokens.mockReturnValue({
      accessToken: "stored-access",
      idToken: "stored-id",
      refreshToken: "stored-refresh",
      clientId: "client",
      expiresAt: Date.now() - 1_000,
    });
    refreshStoredAuthTokens.mockRejectedValue(new TypeError("Failed to fetch"));
    Object.defineProperty(navigator, "onLine", {
      configurable: true,
      get: () => false,
    });
    vi.mocked(fetch).mockResolvedValue(new Response(null, { status: 200 }));
    await authenticatedFetch("https://api.test");
    const [, init] = vi.mocked(fetch).mock.calls[0]!;
    expect(new Headers(init?.headers).get("authorization")).toBe(
      "Bearer stored-access",
    );
    expect(fetchAuthSession).not.toHaveBeenCalled();
    expect(clearStoredAuthTokens).not.toHaveBeenCalled();
  });

  it("does not force-refresh after 401 while offline", async () => {
    Object.defineProperty(navigator, "onLine", {
      configurable: true,
      get: () => false,
    });
    vi.mocked(fetch).mockResolvedValue(new Response(null, { status: 401 }));
    const response = await authenticatedFetch("https://api.test");
    expect(response.status).toBe(401);
    expect(fetch).toHaveBeenCalledTimes(1);
    expect(fetchAuthSession).toHaveBeenCalledTimes(1);
  });
});
