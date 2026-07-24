import { readFileSync } from "node:fs";
import type { PoolConfig } from "pg";

export const DEFAULT_RDS_CA_PATH = "/app/certs/rds-global-bundle.pem";

export type DatabaseEnvironment = NodeJS.ProcessEnv;

export function databaseConnectionString(
  environment: DatabaseEnvironment = process.env
): string {
  if (environment.DATABASE_URL) return environment.DATABASE_URL;
  return new URL(
    `postgresql://${encodeURIComponent(environment.DB_USER ?? "")}:` +
    `${encodeURIComponent(environment.DB_PASSWORD ?? "")}@` +
    `${environment.DB_HOST}:${environment.DB_PORT ?? "5432"}/` +
    `${encodeURIComponent(environment.DB_NAME ?? "ateno_china")}`
  ).toString();
}

export function databaseSsl(
  environment: DatabaseEnvironment = process.env
): PoolConfig["ssl"] {
  if (environment.DB_SSL !== "true") return undefined;
  const caPath = environment.DB_SSL_CA_PATH ?? DEFAULT_RDS_CA_PATH;
  let ca: string;
  try {
    ca = readFileSync(caPath, "utf8");
  } catch {
    throw new Error(`Database TLS CA file is missing or unreadable: ${caPath}`);
  }
  if (!ca.includes("-----BEGIN CERTIFICATE-----")) {
    throw new Error(`Database TLS CA file is invalid: ${caPath}`);
  }
  return { ca, rejectUnauthorized: true };
}

export function postgresPoolConfig(
  environment: DatabaseEnvironment = process.env,
  overrides: PoolConfig = {}
): PoolConfig {
  return {
    connectionString: databaseConnectionString(environment),
    ssl: databaseSsl(environment),
    ...overrides
  };
}
