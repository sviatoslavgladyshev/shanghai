import { describe, expect, it, vi, beforeEach } from "vitest";
import { ApiError } from "../../lib/errors.js";

const jwtVerify = vi.fn();

vi.mock("jose", () => ({
  createRemoteJWKSet: vi.fn(() => vi.fn()),
  jwtVerify: (...args: unknown[]) => jwtVerify(...args)
}));

vi.mock("../../config.js", () => ({
  config: {
    COGNITO_USER_POOL_ID: "ap-east-1_example",
    SOCIAL_AUTH_PEPPER: "unit-test-social-pepper-value",
    GOOGLE_OAUTH_CLIENT_IDS:
      "560941459989-ios.apps.googleusercontent.com,560941459989-web.apps.googleusercontent.com",
    APPLE_OAUTH_CLIENT_IDS: "com.ateno.shanghai,com.ateno.shanghai.web",
    S3_REGION: "ap-east-1"
  },
  cognitoClientIds: ["mobile-client-id", "web-client-id"]
}));

describe("social auth helpers", () => {
  beforeEach(() => {
    jwtVerify.mockReset();
  });

  it("builds hosted and native Cognito usernames", async () => {
    const { socialUsernames } = await import("./social.js");
    expect(socialUsernames("google", "abc")).toEqual({
      hosted: "Google_abc",
      native: "google_abc",
      preferred: "google_abc"
    });
    expect(socialUsernames("apple", "xyz")).toEqual({
      hosted: "SignInWithApple_xyz",
      native: "apple_xyz",
      preferred: "apple_xyz"
    });
  });

  it("detects social Cognito usernames", async () => {
    const { isSocialUsername } = await import("./social.js");
    expect(isSocialUsername("Google_1")).toBe(true);
    expect(isSocialUsername("google_1")).toBe(true);
    expect(isSocialUsername("SignInWithApple_1")).toBe(true);
    expect(isSocialUsername("apple_1")).toBe(true);
    expect(isSocialUsername("user@example.com")).toBe(false);
  });

  it("derives a stable password that meets Cognito policy shape", async () => {
    const { deterministicSocialPassword } = await import("./social.js");
    const first = deterministicSocialPassword("google", "sub-1");
    const second = deterministicSocialPassword("google", "sub-1");
    const other = deterministicSocialPassword("apple", "sub-1");
    expect(first).toBe(second);
    expect(first).not.toBe(other);
    expect(first.length).toBeGreaterThanOrEqual(10);
    expect(first).toMatch(/[A-Z]/);
    expect(first).toMatch(/[a-z]/);
    expect(first).toMatch(/\d/);
  });

  it("hashes nonces for Apple/Google claim comparison", async () => {
    const { hashSocialNonce } = await import("./social.js");
    expect(hashSocialNonce("abc")).toHaveLength(64);
    expect(hashSocialNonce("abc")).toBe(hashSocialNonce("abc"));
  });
});

describe("Google ID token verification", () => {
  beforeEach(() => {
    jwtVerify.mockReset();
  });

  it("accepts a valid iOS client audience", async () => {
    jwtVerify.mockResolvedValue({
      payload: {
        sub: "google-sub-ios",
        email: "user@gmail.com",
        email_verified: true,
        name: "Test User"
      }
    });
    const { verifyGoogleIdToken } = await import("./social.js");
    const identity = await verifyGoogleIdToken("header.payload.signature");
    expect(identity).toMatchObject({
      provider: "google",
      subject: "google-sub-ios",
      email: "user@gmail.com"
    });
    expect(jwtVerify.mock.calls[0]?.[2]).toMatchObject({
      audience: expect.arrayContaining([
        "560941459989-ios.apps.googleusercontent.com",
        "560941459989-web.apps.googleusercontent.com"
      ])
    });
  });

  it("accepts a valid web client audience", async () => {
    jwtVerify.mockResolvedValue({
      payload: { sub: "google-sub-web", email: "web@gmail.com", email_verified: "true" }
    });
    const { verifyGoogleIdToken } = await import("./social.js");
    await expect(verifyGoogleIdToken("header.payload.signature")).resolves.toMatchObject({
      subject: "google-sub-web"
    });
  });

  it("rejects invalid audience / issuer / expired / malformed tokens", async () => {
    const { verifyGoogleIdToken } = await import("./social.js");
    jwtVerify.mockRejectedValue(new Error("unexpected \"aud\" claim value"));
    await expect(verifyGoogleIdToken("bad.token.value")).rejects.toMatchObject({
      code: "INVALID_ID_TOKEN",
      statusCode: 401
    } satisfies Partial<ApiError>);

    jwtVerify.mockRejectedValue(new Error("unexpected \"iss\" claim value"));
    await expect(verifyGoogleIdToken("bad.token.value")).rejects.toBeInstanceOf(ApiError);

    jwtVerify.mockRejectedValue(new Error("\"exp\" claim timestamp check failed"));
    await expect(verifyGoogleIdToken("bad.token.value")).rejects.toBeInstanceOf(ApiError);

    jwtVerify.mockRejectedValue(new Error("Invalid Compact JWS"));
    await expect(verifyGoogleIdToken("not-a-jwt")).rejects.toBeInstanceOf(ApiError);
  });

  it("rejects tokens missing subject", async () => {
    jwtVerify.mockResolvedValue({ payload: { email: "nouser@gmail.com" } });
    const { verifyGoogleIdToken } = await import("./social.js");
    await expect(verifyGoogleIdToken("header.payload.signature")).rejects.toMatchObject({
      code: "INVALID_ID_TOKEN"
    });
  });
});

describe("Apple ID token verification", () => {
  beforeEach(() => {
    jwtVerify.mockReset();
  });

  it("accepts native bundle ID audience", async () => {
    jwtVerify.mockResolvedValue({
      payload: {
        sub: "apple-sub-native",
        email: "user@privaterelay.appleid.com",
        email_verified: true
      }
    });
    const { verifyAppleIdToken } = await import("./social.js");
    const identity = await verifyAppleIdToken("header.payload.signature");
    expect(identity).toMatchObject({
      provider: "apple",
      subject: "apple-sub-native",
      email: "user@privaterelay.appleid.com",
      emailVerified: true
    });
  });

  it("accepts Services ID audience and repeat login without email", async () => {
    jwtVerify.mockResolvedValue({ payload: { sub: "apple-sub-web" } });
    const { verifyAppleIdToken } = await import("./social.js");
    await expect(verifyAppleIdToken("header.payload.signature")).resolves.toMatchObject({
      subject: "apple-sub-web",
      email: undefined
    });
  });

  it("rejects invalid audience / issuer / expired / malformed tokens", async () => {
    const { verifyAppleIdToken } = await import("./social.js");
    jwtVerify.mockRejectedValue(new Error("unexpected \"aud\" claim value"));
    await expect(verifyAppleIdToken("bad.token.value")).rejects.toBeInstanceOf(ApiError);

    jwtVerify.mockRejectedValue(new Error("unexpected \"iss\" claim value"));
    await expect(verifyAppleIdToken("bad.token.value")).rejects.toBeInstanceOf(ApiError);

    jwtVerify.mockRejectedValue(new Error("\"exp\" claim timestamp check failed"));
    await expect(verifyAppleIdToken("bad.token.value")).rejects.toBeInstanceOf(ApiError);

    jwtVerify.mockRejectedValue(new Error("Invalid Compact JWS"));
    await expect(verifyAppleIdToken("not-a-jwt")).rejects.toBeInstanceOf(ApiError);
  });

  it("rejects tokens missing subject", async () => {
    jwtVerify.mockResolvedValue({ payload: { email: "a@privaterelay.appleid.com" } });
    const { verifyAppleIdToken } = await import("./social.js");
    await expect(verifyAppleIdToken("header.payload.signature")).rejects.toMatchObject({
      code: "INVALID_ID_TOKEN"
    });
  });

  it("rejects nonce mismatch when a nonce is required", async () => {
    const { hashSocialNonce, verifyAppleIdToken } = await import("./social.js");
    jwtVerify.mockResolvedValue({
      payload: { sub: "apple-sub", nonce: hashSocialNonce("expected-nonce") }
    });
    await expect(
      verifyAppleIdToken("header.payload.signature", { nonce: "other-nonce" })
    ).rejects.toMatchObject({ code: "INVALID_ID_TOKEN" });

    await expect(
      verifyAppleIdToken("header.payload.signature", { nonce: "expected-nonce" })
    ).resolves.toMatchObject({ subject: "apple-sub" });
  });
});
