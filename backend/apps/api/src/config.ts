import { z } from "zod";
import { loadLocalEnvFiles } from "./lib/load-local-env.js";
import { resolvePem } from "./lib/pem.js";

loadLocalEnvFiles();

const schema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().positive().default(8080),
  LOG_LEVEL: z.string().default("info"),
  EMAIL_DELIVERY_MODE: z.enum(["disabled", "log", "ses"]).default("log"),
  SES_REGION: z.string().min(1).optional(),
  AWS_REGION: z.string().min(1).optional(),
  DATABASE_URL: z.string().min(1).optional(),
  DB_HOST: z.string().min(1).optional(),
  DB_PORT: z.coerce.number().int().positive().default(5432),
  DB_NAME: z.string().min(1).default("ateno_china"),
  DB_USER: z.string().min(1).optional(),
  DB_PASSWORD: z.string().min(1).optional(),
  DB_SSL: z.coerce.boolean().default(false),
  COGNITO_USER_POOL_ID: z.string().min(1).optional(),
  COGNITO_CLIENT_IDS: z.string().min(1).optional(),
  COGNITO_DOMAIN: z.string().url().optional(),
  SOCIAL_AUTH_PEPPER: z.string().min(16).optional(),
  GOOGLE_OAUTH_CLIENT_IDS: z.string().optional(),
  APPLE_OAUTH_CLIENT_IDS: z.string().optional(),
  BUSINESS_PORTAL_URL: z.string().url().default("http://localhost:3000"),
  PLATFORM_ADMIN_PORTAL_URL: z.string().url().default("http://localhost:3001"),
  /** Read-only public booking/coupon viewer (Messages / WhatsApp share links). */
  PUBLIC_WEB_BASE_URL: z.string().url().default("http://localhost:3002"),
  INVITATION_FROM_EMAIL: z.string().trim().email().optional(),
  PLATFORM_ADMIN_INVITE_FROM_EMAIL: z.string().trim().email().optional(),
  BUSINESS_INVITE_FROM_EMAIL: z.string().trim().email().optional(),
  PLATFORM_ADMIN_INVITATION_TTL_HOURS: z.coerce.number().int().min(1).max(720).default(72),
  BUSINESS_INVITATION_TTL_HOURS: z.coerce.number().int().min(1).max(720).default(168),
  CORS_ORIGINS: z.string().default("http://localhost:3000,http://localhost:3001,http://localhost:3002"),
  S3_ENDPOINT: z.string().url().optional(),
  S3_REGION: z.string().default("ap-east-1"),
  S3_BUCKET: z.string().default("ateno-local"),
  S3_ACCESS_KEY_ID: z.string().optional(),
  S3_SECRET_ACCESS_KEY: z.string().optional(),
  S3_FORCE_PATH_STYLE: z.coerce.boolean().default(false),
  AMAP_SERVER_KEY: z.string().optional(),
  /** Alias for AMAP_SERVER_KEY (Web服务 REST key). */
  AMAP_WEB_SERVICE_KEY: z.string().optional(),
  AMAP_WEB_KEY: z.string().optional(),
  AMAP_SECURITY_CODE: z.string().optional(),
  AMAP_BASE_URL: z.string().url().default("https://restapi.amap.com"),
  /** Optional — enables menu/photo → structured catalog extraction. */
  OPENAI_API_KEY: z.string().min(1).optional(),
  OPENAI_BASE_URL: z.string().url().default("https://api.openai.com/v1"),
  OPENAI_VISION_MODEL: z.string().min(1).default("gpt-4o-mini"),
  /** AES-256 master secret for message bodies at rest. Falls back to SOCIAL_AUTH_PEPPER in dev. */
  MESSAGE_ENCRYPTION_KEY: z.string().min(16).optional(),
  /** Optional Apple Wallet Pass Type signing material. */
  APPLE_PASS_TYPE_IDENTIFIER: z.string().min(3).optional(),
  /** Alias accepted for local/docs compatibility. */
  APPLE_PASS_TYPE_ID: z.string().min(3).optional(),
  APPLE_TEAM_IDENTIFIER: z.string().min(5).optional(),
  APPLE_TEAM_ID: z.string().min(5).optional(),
  APPLE_PASS_ORGANIZATION: z.string().min(2).optional(),
  APPLE_PASS_CERT_PEM: z.string().min(32).optional(),
  APPLE_PASS_KEY_PEM: z.string().min(32).optional(),
  APPLE_WWDR_CERT_PEM: z.string().min(32).optional(),
  APPLE_PASS_CERT_PATH: z.string().min(1).optional(),
  APPLE_PASS_KEY_PATH: z.string().min(1).optional(),
  APPLE_WWDR_CERT_PATH: z.string().min(1).optional(),
  /** Optional Google Wallet issuer + service account — left disabled until credentials exist. */
  GOOGLE_WALLET_ISSUER_ID: z.string().min(3).optional(),
  GOOGLE_WALLET_SA_EMAIL: z.string().email().optional(),
  GOOGLE_WALLET_SA_PRIVATE_KEY: z.string().min(32).optional(),
  GOOGLE_WALLET_SA_PRIVATE_KEY_PATH: z.string().min(1).optional(),
}).superRefine((value, context) => {
  if (value.EMAIL_DELIVERY_MODE === "ses" && !value.SES_REGION) {
    context.addIssue({
      code: z.ZodIssueCode.custom,
      path: ["SES_REGION"],
      message: "SES_REGION is required when EMAIL_DELIVERY_MODE=ses"
    });
  }

  if (value.NODE_ENV === "production") {
    for (const key of ["COGNITO_USER_POOL_ID", "COGNITO_CLIENT_IDS"] as const) {
      if (!value[key]) context.addIssue({
        code: z.ZodIssueCode.custom,
        path: [key],
        message: `${key} is required in production`
      });
    }
    if (value.EMAIL_DELIVERY_MODE === "ses") {
      const platformSender = value.PLATFORM_ADMIN_INVITE_FROM_EMAIL ?? value.INVITATION_FROM_EMAIL;
      const businessSender = value.BUSINESS_INVITE_FROM_EMAIL ?? value.INVITATION_FROM_EMAIL;
      if (!platformSender) {
        context.addIssue({
          code: z.ZodIssueCode.custom,
          path: ["PLATFORM_ADMIN_INVITE_FROM_EMAIL"],
          message: "A platform-admin invitation sender is required when EMAIL_DELIVERY_MODE=ses"
        });
      }
      if (!businessSender) {
        context.addIssue({
          code: z.ZodIssueCode.custom,
          path: ["BUSINESS_INVITE_FROM_EMAIL"],
          message: "A business invitation sender is required when EMAIL_DELIVERY_MODE=ses"
        });
      }
    }
  }
  if (value.DATABASE_URL) return;
  for (const key of ["DB_HOST", "DB_USER", "DB_PASSWORD"] as const) {
    if (!value[key]) {
      context.addIssue({
        code: z.ZodIssueCode.custom,
        path: [key],
        message: `${key} is required when DATABASE_URL is not set`
      });
    }
  }
});

const parsed = schema.parse(process.env);

export type AppConfig = z.infer<typeof schema> & {
  applePassTypeIdentifier?: string;
  appleTeamIdentifier?: string;
  applePassCertPem?: string | null;
  applePassKeyPem?: string | null;
  appleWwdrCertPem?: string | null;
};

function withResolvedAppleWallet(value: z.infer<typeof schema>): AppConfig {
  return {
    ...value,
    AMAP_SERVER_KEY: value.AMAP_SERVER_KEY || value.AMAP_WEB_SERVICE_KEY,
    applePassTypeIdentifier:
      value.APPLE_PASS_TYPE_IDENTIFIER ?? value.APPLE_PASS_TYPE_ID,
    appleTeamIdentifier: value.APPLE_TEAM_IDENTIFIER ?? value.APPLE_TEAM_ID,
    applePassCertPem: resolvePem(value.APPLE_PASS_CERT_PEM, value.APPLE_PASS_CERT_PATH),
    applePassKeyPem: resolvePem(value.APPLE_PASS_KEY_PEM, value.APPLE_PASS_KEY_PATH),
    appleWwdrCertPem: resolvePem(value.APPLE_WWDR_CERT_PEM, value.APPLE_WWDR_CERT_PATH),
  };
}

export const config = withResolvedAppleWallet(parsed);

export class ConfigurationError extends Error {
  readonly code: string;

  constructor(message: string, code: string) {
    super(message);
    this.name = "ConfigurationError";
    this.code = code;
  }
}

export type EmailDeliveryMode = AppConfig["EMAIL_DELIVERY_MODE"];

export function resolvePlatformAdminInvitationSender(): string | null {
  return config.PLATFORM_ADMIN_INVITE_FROM_EMAIL ?? config.INVITATION_FROM_EMAIL ?? null;
}

export function resolveBusinessInvitationSender(): string | null {
  return config.BUSINESS_INVITE_FROM_EMAIL ?? config.INVITATION_FROM_EMAIL ?? null;
}

export function invitationMailRegion(): string {
  if (!config.SES_REGION) {
    throw new ConfigurationError(
      "SES_REGION is required when EMAIL_DELIVERY_MODE=ses.",
      "SES_REGION_NOT_CONFIGURED"
    );
  }
  return config.SES_REGION;
}

export const databaseUrl = config.DATABASE_URL ?? new URL(
  `postgresql://${encodeURIComponent(config.DB_USER!)}:${encodeURIComponent(config.DB_PASSWORD!)}@${config.DB_HOST}:${config.DB_PORT}/${encodeURIComponent(config.DB_NAME)}`
).toString();
export const corsOrigins = new Set(
  [
    ...config.CORS_ORIGINS.split(",").map((value) => value.trim()).filter(Boolean),
    config.PUBLIC_WEB_BASE_URL,
  ].filter(Boolean),
);
export const cognitoClientIds = (config.COGNITO_CLIENT_IDS ?? "")
  .split(",").map((value) => value.trim()).filter(Boolean);
