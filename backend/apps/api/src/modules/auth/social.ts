import { createHash, createHmac, randomBytes } from "node:crypto";
import {
  AdminCreateUserCommand,
  AdminGetUserCommand,
  AdminInitiateAuthCommand,
  AdminSetUserPasswordCommand,
  AdminUpdateUserAttributesCommand,
  CognitoIdentityProviderClient,
  ListUsersCommand,
  UserNotFoundException,
  UsernameExistsException
} from "@aws-sdk/client-cognito-identity-provider";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { cognitoClientIds, config } from "../../config.js";
import { ApiError } from "../../lib/errors.js";

export type SocialProvider = "google" | "apple";

type SocialIdentity = {
  provider: SocialProvider;
  subject: string;
  email?: string;
  emailVerified: boolean;
  fullName?: string;
};

type SocialTokens = {
  accessToken: string;
  idToken: string;
  refreshToken?: string;
  expiresIn: number;
};

const cognito = new CognitoIdentityProviderClient({ region: config.S3_REGION });
const googleJwks = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));
const appleJwks = createRemoteJWKSet(new URL("https://appleid.apple.com/auth/keys"));

function csvSet(raw: string | undefined): Set<string> {
  return new Set(
    (raw ?? "")
      .split(",")
      .map((value) => value.trim())
      .filter(Boolean)
  );
}

export function hashSocialNonce(nonce: string): string {
  return createHash("sha256").update(nonce, "utf8").digest("hex");
}

function assertNonceMatch(payloadNonce: unknown, expectedNonce: string | undefined): void {
  if (!expectedNonce) return;
  if (typeof payloadNonce !== "string" || !payloadNonce) {
    throw new ApiError(401, "INVALID_ID_TOKEN", "Identity token nonce is missing.");
  }
  const hashedHex = hashSocialNonce(expectedNonce);
  const hashedBase64Url = createHash("sha256")
    .update(expectedNonce, "utf8")
    .digest("base64url");
  if (
    payloadNonce !== hashedHex &&
    payloadNonce !== hashedBase64Url &&
    payloadNonce !== expectedNonce
  ) {
    throw new ApiError(401, "INVALID_ID_TOKEN", "Identity token nonce mismatch.");
  }
}

export function isSocialUsername(username: string): boolean {
  return /^(Google_|google_|SignInWithApple_|apple_)/.test(username);
}

export function socialPreferredUsername(provider: SocialProvider, subject: string): string {
  return provider === "google" ? `google_${subject}` : `apple_${subject}`;
}

export function socialUsernames(provider: SocialProvider, subject: string): {
  hosted: string;
  native: string;
  preferred: string;
} {
  if (provider === "google") {
    return {
      hosted: `Google_${subject}`,
      native: `google_${subject}`,
      preferred: socialPreferredUsername(provider, subject)
    };
  }
  return {
    hosted: `SignInWithApple_${subject}`,
    native: `apple_${subject}`,
    preferred: socialPreferredUsername(provider, subject)
  };
}

/** Deterministic password that satisfies Cognito policy for social-only users. */
export function deterministicSocialPassword(
  provider: SocialProvider,
  subject: string,
  pepper = config.SOCIAL_AUTH_PEPPER
): string {
  if (!pepper) {
    throw new ApiError(503, "SOCIAL_AUTH_UNAVAILABLE", "Social sign-in is not configured.");
  }
  const digest = createHmac("sha256", pepper)
    .update(`${provider}:${subject}`)
    .digest("base64url");
  return `Aa1${digest}`.slice(0, 64);
}

export async function verifyGoogleIdToken(
  idToken: string,
  options?: { nonce?: string }
): Promise<SocialIdentity> {
  const audiences = csvSet(config.GOOGLE_OAUTH_CLIENT_IDS);
  if (audiences.size === 0) {
    throw new ApiError(503, "SOCIAL_AUTH_UNAVAILABLE", "Google sign-in is not configured.");
  }
  try {
    const { payload } = await jwtVerify(idToken, googleJwks, {
      issuer: ["https://accounts.google.com", "accounts.google.com"],
      audience: [...audiences]
    });
    assertNonceMatch(payload.nonce, options?.nonce);
    const subject = String(payload.sub ?? "");
    if (!subject) {
      throw new ApiError(401, "INVALID_ID_TOKEN", "Google identity token is missing subject.");
    }
    const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : undefined;
    const given =
      typeof payload.given_name === "string" ? payload.given_name.trim() : "";
    const family =
      typeof payload.family_name === "string" ? payload.family_name.trim() : "";
    const fullFromParts = given && family ? `${given} ${family}` : "";
    const nameClaim = typeof payload.name === "string" ? payload.name.trim() : "";
    const fullName =
      fullFromParts ||
      (nameClaim.includes(" ") ? nameClaim : "") ||
      given ||
      nameClaim ||
      undefined;
    return {
      provider: "google",
      subject,
      email,
      emailVerified: payload.email_verified === true || payload.email_verified === "true",
      fullName: fullName || undefined
    };
  } catch (error) {
    if (error instanceof ApiError) throw error;
    throw new ApiError(401, "INVALID_ID_TOKEN", "Google identity token is invalid.");
  }
}

export async function verifyAppleIdToken(
  idToken: string,
  options?: { nonce?: string }
): Promise<SocialIdentity> {
  const audiences = csvSet(config.APPLE_OAUTH_CLIENT_IDS);
  if (audiences.size === 0) {
    throw new ApiError(503, "SOCIAL_AUTH_UNAVAILABLE", "Apple sign-in is not configured.");
  }
  try {
    const { payload } = await jwtVerify(idToken, appleJwks, {
      issuer: "https://appleid.apple.com",
      audience: [...audiences]
    });
    assertNonceMatch(payload.nonce, options?.nonce);
    const subject = String(payload.sub ?? "");
    if (!subject) {
      throw new ApiError(401, "INVALID_ID_TOKEN", "Apple identity token is missing subject.");
    }
    const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : undefined;
    return {
      provider: "apple",
      subject,
      email,
      emailVerified:
        payload.email_verified === true ||
        payload.email_verified === "true" ||
        Boolean(email)
    };
  } catch (error) {
    if (error instanceof ApiError) throw error;
    throw new ApiError(401, "INVALID_ID_TOKEN", "Apple identity token is invalid.");
  }
}

export async function verifySocialIdToken(
  provider: SocialProvider,
  idToken: string,
  options?: { nonce?: string }
): Promise<SocialIdentity> {
  return provider === "google"
    ? verifyGoogleIdToken(idToken, options)
    : verifyAppleIdToken(idToken, options);
}

async function getUserByUsername(username: string): Promise<{ username: string } | null> {
  if (!config.COGNITO_USER_POOL_ID) return null;
  try {
    const result = await cognito.send(new AdminGetUserCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      Username: username
    }));
    return { username: result.Username ?? username };
  } catch (error) {
    if (error instanceof UserNotFoundException) return null;
    throw error;
  }
}

async function getUserPreferredUsername(username: string): Promise<string | undefined> {
  if (!config.COGNITO_USER_POOL_ID) return undefined;
  try {
    const result = await cognito.send(new AdminGetUserCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      Username: username
    }));
    return result.UserAttributes?.find((attribute) => attribute.Name === "preferred_username")
      ?.Value
      ?.trim() || undefined;
  } catch (error) {
    if (error instanceof UserNotFoundException) return undefined;
    throw error;
  }
}

async function findUserByEmail(email: string): Promise<{ username: string } | null> {
  if (!config.COGNITO_USER_POOL_ID) return null;
  const result = await cognito.send(new ListUsersCommand({
    UserPoolId: config.COGNITO_USER_POOL_ID,
    Filter: `email = "${email.replaceAll('"', "")}"`,
    Limit: 2
  }));
  const users = result.Users ?? [];
  if (users.length === 0) return null;
  const username = users[0]?.Username;
  if (!username) return null;
  return { username };
}

async function findUserByPreferredUsername(
  preferredUsername: string
): Promise<{ username: string } | null> {
  if (!config.COGNITO_USER_POOL_ID) return null;
  const result = await cognito.send(new ListUsersCommand({
    UserPoolId: config.COGNITO_USER_POOL_ID,
    Filter: `preferred_username = "${preferredUsername.replaceAll('"', "")}"`,
    Limit: 2
  }));
  const username = result.Users?.[0]?.Username;
  if (!username) return null;
  return { username };
}

async function ensureSocialUser(
  identity: SocialIdentity,
  fullName?: string
): Promise<string> {
  if (!config.COGNITO_USER_POOL_ID) {
    throw new ApiError(503, "COGNITO_NOT_CONFIGURED", "Sign-in is temporarily unavailable. Try again later.");
  }

  const names = socialUsernames(identity.provider, identity.subject);
  const existing =
    (await findUserByPreferredUsername(names.preferred)) ??
    (await getUserByUsername(names.hosted)) ??
    (await getUserByUsername(names.native));

  if (existing) {
    // Keep preferred_username stamped so repeat Apple logins without email still resolve.
    await maybeSetPreferredUsername(existing.username, names.preferred);
    return existing.username;
  }

  if (identity.email) {
    const byEmail = await findUserByEmail(identity.email);
    if (byEmail) {
      if (byEmail.username === names.hosted || byEmail.username === names.native) {
        await maybeSetPreferredUsername(byEmail.username, names.preferred);
        return byEmail.username;
      }

      const existingPreferred = await getUserPreferredUsername(byEmail.username);
      if (
        isSocialUsername(byEmail.username) ||
        (existingPreferred &&
          isSocialUsername(existingPreferred) &&
          existingPreferred !== names.preferred)
      ) {
        throw new ApiError(
          409,
          "EMAIL_IN_USE",
          "An account with this email already exists for a different sign-in method."
        );
      }

      if (!identity.emailVerified) {
        throw new ApiError(
          409,
          "EMAIL_IN_USE",
          "An account with this email already exists. Sign in with email and password."
        );
      }

      await maybeSetPreferredUsername(byEmail.username, names.preferred);
      return byEmail.username;
    }
  }

  if (!identity.email) {
    throw new ApiError(
      422,
      "EMAIL_REQUIRED",
      "Email is required the first time you sign in with this provider."
    );
  }

  // This user pool uses email-as-username. Do not create apple_/google_ usernames.
  const attributes = [
    { Name: "email", Value: identity.email },
    { Name: "email_verified", Value: "true" },
    { Name: "preferred_username", Value: names.preferred }
  ];
  const name = (fullName ?? identity.fullName)?.trim();
  if (name) {
    attributes.push({ Name: "name", Value: name });
  }

  try {
    await cognito.send(new AdminCreateUserCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      Username: identity.email,
      MessageAction: "SUPPRESS",
      UserAttributes: attributes
    }));
    return identity.email;
  } catch (error) {
    if (error instanceof UsernameExistsException) {
      return identity.email;
    }
    const errorName = error && typeof error === "object" && "name" in error
      ? String((error as { name: unknown }).name)
      : "";
    if (errorName === "AliasExistsException" || errorName === "InvalidParameterException") {
      if (identity.emailVerified) {
        const byEmail = await findUserByEmail(identity.email);
        if (byEmail) {
          await maybeSetPreferredUsername(byEmail.username, names.preferred);
          return byEmail.username;
        }
      }
      throw new ApiError(
        409,
        "EMAIL_IN_USE",
        "An account with this email already exists. Sign in with email and password."
      );
    }
    throw error;
  }
}

async function maybeSetPreferredUsername(username: string, preferred: string): Promise<void> {
  if (!config.COGNITO_USER_POOL_ID) return;
  try {
    await cognito.send(new AdminUpdateUserAttributesCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      Username: username,
      UserAttributes: [{ Name: "preferred_username", Value: preferred }]
    }));
  } catch {
    // Best-effort marker for provider subject lookup.
  }
}

async function setSocialPassword(username: string, password: string): Promise<void> {
  await cognito.send(new AdminSetUserPasswordCommand({
    UserPoolId: config.COGNITO_USER_POOL_ID,
    Username: username,
    Password: password,
    Permanent: true
  }));
}

async function maybeUpdateProfile(
  username: string,
  identity: SocialIdentity,
  fullName?: string
): Promise<void> {
  const attributes: Array<{ Name: string; Value: string }> = [];
  const name = (fullName ?? identity.fullName)?.trim();
  if (name) {
    attributes.push({ Name: "name", Value: name });
  }
  if (identity.email) {
    attributes.push({ Name: "email", Value: identity.email });
    attributes.push({ Name: "email_verified", Value: "true" });
  }
  attributes.push({
    Name: "preferred_username",
    Value: socialPreferredUsername(identity.provider, identity.subject)
  });
  if (!config.COGNITO_USER_POOL_ID) return;
  try {
    await cognito.send(new AdminUpdateUserAttributesCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      Username: username,
      UserAttributes: attributes
    }));
  } catch {
    // Profile enrichment is best-effort; sign-in should still succeed.
  }
}

export async function exchangeSocialSignIn(input: {
  provider: SocialProvider;
  idToken: string;
  clientId: string;
  fullName?: string;
  nonce?: string;
}): Promise<SocialTokens> {
  if (!config.COGNITO_USER_POOL_ID) {
    throw new ApiError(503, "COGNITO_NOT_CONFIGURED", "Sign-in is temporarily unavailable. Try again later.");
  }
  if (!cognitoClientIds.includes(input.clientId)) {
    throw new ApiError(400, "INVALID_CLIENT_ID", "This sign-in client is not allowed.");
  }

  const identity = await verifySocialIdToken(input.provider, input.idToken, {
    nonce: input.nonce
  });
  const username = await ensureSocialUser(identity, input.fullName);
  const password = deterministicSocialPassword(identity.provider, identity.subject);

  try {
    await setSocialPassword(username, password);
    await maybeUpdateProfile(username, identity, input.fullName);

    const auth = await cognito.send(new AdminInitiateAuthCommand({
      UserPoolId: config.COGNITO_USER_POOL_ID,
      ClientId: input.clientId,
      AuthFlow: "ADMIN_USER_PASSWORD_AUTH",
      AuthParameters: {
        USERNAME: username,
        PASSWORD: password
      }
    }));

    const result = auth.AuthenticationResult;
    if (!result?.AccessToken || !result.IdToken) {
      throw new ApiError(
        502,
        "AUTH_FLOW_NOT_COMPLETED",
        "Sign-in did not return session tokens."
      );
    }

    return {
      accessToken: result.AccessToken,
      idToken: result.IdToken,
      refreshToken: result.RefreshToken,
      expiresIn: result.ExpiresIn ?? 900
    };
  } catch (error) {
    if (error instanceof ApiError) throw error;
    throw new ApiError(
      502,
      "SOCIAL_BRIDGE_FAILED",
      "Could not complete social sign-in. Please try again."
    );
  }
}

/** Test helper: create a random opaque value suitable for Apple/Google nonce. */
export function createSocialNonce(): string {
  return randomBytes(16).toString("hex");
}
