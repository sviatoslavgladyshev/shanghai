import type { AccessClaims } from "./lib/tokens.js";

declare module "fastify" {
  interface FastifyRequest {
    auth: AccessClaims | null;
  }
}
