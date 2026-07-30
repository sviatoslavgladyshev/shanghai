import type { FastifyInstance, FastifyRequest } from "fastify";
import { pool } from "../database/pool.js";
import { ApiError } from "../lib/errors.js";
import { verifyCognitoAccessToken } from "../lib/tokens.js";

export async function authPlugin(app: FastifyInstance): Promise<void> {
  app.decorateRequest("auth", null);
  app.addHook("onRequest", async (request) => {
    const header = request.headers.authorization;
    if (!header) {
      if (process.env.NODE_ENV !== "production") {
        request.log.debug({ authFailure: "missing_authorization" }, "request has no authorization header");
      }
      return;
    }
    if (!header.startsWith("Bearer ") || header.length <= 7) {
      if (process.env.NODE_ENV !== "production") {
        request.log.debug({ authFailure: "malformed_bearer" }, "request has malformed bearer authorization");
      }
      throw new ApiError(401, "INVALID_ACCESS_TOKEN", "Authorization header must contain a bearer token.");
    }
    try {
      const identity = await verifyCognitoAccessToken(header.slice(7));
      const user = await pool.query<{ role: string }>(
        `INSERT INTO users(id,email,display_name,email_verified_at)
         VALUES($1,$2,$3,now())
         ON CONFLICT(id) DO UPDATE SET last_login_at=now()
         RETURNING role`,
        // Never seed display_name from Cognito username/email — collect a real name later.
        [identity.sub, `${identity.sub}@cognito.local`, ""]
      );
      request.auth = { ...identity, role: user.rows[0]!.role };
    } catch (error) {
      if (process.env.NODE_ENV !== "production") {
        request.log.debug({
          authFailure: "cognito_verification_failed",
          verifierError: error instanceof Error ? error.name : "UnknownError"
        }, "Cognito access-token verification failed");
      }
      throw new ApiError(401, "INVALID_ACCESS_TOKEN", "Your session is invalid or expired. Please sign in again.");
    }
  });
}

export function requireUser(request: FastifyRequest): NonNullable<FastifyRequest["auth"]> {
  if (!request.auth) throw new ApiError(401, "AUTH_REQUIRED", "Authentication is required.");
  return request.auth;
}

export function requireRole(request: FastifyRequest, roles: string[]) {
  const auth = requireUser(request);
  if (!roles.includes(auth.role)) {
    throw new ApiError(403, "FORBIDDEN", "You do not have permission for this action.");
  }
  return auth;
}
