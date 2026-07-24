import { CognitoJwtVerifier } from "aws-jwt-verify";
import { cognitoClientIds, config } from "../config.js";

export type AccessClaims = {
  sub: string;
  role: string;
  username: string;
  clientId: string;
};

const verifier = config.COGNITO_USER_POOL_ID && cognitoClientIds.length
  ? CognitoJwtVerifier.create({
      userPoolId: config.COGNITO_USER_POOL_ID,
      tokenUse: "access",
      clientId: cognitoClientIds
    })
  : null;

export async function verifyCognitoAccessToken(token: string) {
  if (!verifier) throw new Error("Cognito verifier is not configured");
  const payload = await verifier.verify(token);
  if (!payload.sub || !payload.client_id || !payload.username) {
    throw new Error("Required Cognito access-token claims are missing");
  }
  return {
    sub: payload.sub,
    username: payload.username,
    clientId: payload.client_id
  };
}
