import type { FastifyInstance } from "fastify";
import { cognitoClientIds, config } from "../../config.js";
import { requireUser } from "../../plugins/auth.js";

export async function authRoutes(app: FastifyInstance) {
  app.get("/config", async () => ({
    data: {
      userPoolId: config.COGNITO_USER_POOL_ID,
      clientIds: cognitoClientIds,
      domain: config.COGNITO_DOMAIN,
      authorizationFlow: "authorization_code_pkce"
    }
  }));
  app.get("/session", async (request) => ({ data: requireUser(request) }));
}
