import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { App } from "aws-cdk-lib";
import { AtenoPlatformStack } from "../lib/platform-stack.js";

const app = new App();
const environment = String(app.node.tryGetContext("environment") ?? "dev");
const root = path.dirname(fileURLToPath(import.meta.url));
const configPath = path.join(root, "../../config", `${environment}.json`);
const configuration = JSON.parse(readFileSync(configPath, "utf8"));
if (process.env.API_DOMAIN_NAME || process.env.API_CERTIFICATE_ARN) {
  configuration.domainName = process.env.API_DOMAIN_NAME;
  configuration.certificateArn = process.env.API_CERTIFICATE_ARN;
}
if (process.env.VAPID_SECRET_ARN) configuration.vapidSecretArn = process.env.VAPID_SECRET_ARN;
if (process.env.VAPID_PUBLIC_KEY) configuration.vapidPublicKey = process.env.VAPID_PUBLIC_KEY;
if (process.env.APNS_SECRET_ARN) configuration.apnsSecretArn = process.env.APNS_SECRET_ARN;
if (process.env.BUSINESS_ID) configuration.businessId = process.env.BUSINESS_ID;
if (process.env.GOOGLE_IDP_SECRET_ARN) {
  configuration.googleIdentityProviderSecretArn = process.env.GOOGLE_IDP_SECRET_ARN;
}
if (process.env.APPLE_IDP_SECRET_ARN) {
  configuration.appleIdentityProviderSecretArn = process.env.APPLE_IDP_SECRET_ARN;
}
    if (process.env.OPENAI_SECRET_ARN) {
  configuration.openaiSecretArn = process.env.OPENAI_SECRET_ARN;
}
if (process.env.APPLE_WALLET_SECRET_ARN) {
  configuration.appleWalletSecretArn = process.env.APPLE_WALLET_SECRET_ARN;
}
if (process.env.AMAP_SECRET_ARN) {
  configuration.amapSecretArn = process.env.AMAP_SECRET_ARN;
}
if (process.env.GOOGLE_OAUTH_CLIENT_IDS) {
  configuration.googleOauthClientIds = process.env.GOOGLE_OAUTH_CLIENT_IDS;
}
if (process.env.GOOGLE_WEB_CLIENT_ID) {
  configuration.googleWebClientId = process.env.GOOGLE_WEB_CLIENT_ID;
}
if (process.env.APPLE_OAUTH_CLIENT_IDS) {
  configuration.appleOauthClientIds = process.env.APPLE_OAUTH_CLIENT_IDS;
}
if (process.env.APPLE_SERVICES_CLIENT_ID) {
  configuration.appleServicesClientId = process.env.APPLE_SERVICES_CLIENT_ID;
}
new AtenoPlatformStack(app, `AtenoChina-${environment}`, {
  env: {
    account: configuration.account ?? process.env.CDK_DEFAULT_ACCOUNT,
    region: configuration.region
  },
  configuration
});
