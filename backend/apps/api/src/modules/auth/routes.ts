import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { cognitoClientIds, config } from "../../config.js";
import { requireUser } from "../../plugins/auth.js";
import { exchangeSocialSignIn } from "./social.js";

const socialBody = z.object({
  provider: z.enum(["google", "apple"]),
  idToken: z.string().min(20),
  clientId: z.string().min(1),
  fullName: z.string().trim().min(1).max(120).optional(),
  nonce: z.string().trim().min(8).max(128).optional()
});

export async function authRoutes(app: FastifyInstance) {
  app.get("/config", async () => ({
    data: {
      userPoolId: config.COGNITO_USER_POOL_ID,
      clientIds: cognitoClientIds,
      domain: config.COGNITO_DOMAIN,
      authorizationFlow: "authorization_code_pkce",
      socialProviders: [
        ...(config.GOOGLE_OAUTH_CLIENT_IDS ? ["google"] as const : []),
        ...(config.APPLE_OAUTH_CLIENT_IDS ? ["apple"] as const : [])
      ]
    }
  }));

  app.post("/social", async (request) => {
    const body = socialBody.parse(request.body);
    const tokens = await exchangeSocialSignIn(body);
    return { data: tokens };
  });

  app.get("/session", async (request) => ({ data: requireUser(request) }));
}
