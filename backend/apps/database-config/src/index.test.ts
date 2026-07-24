import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import {
  DEFAULT_RDS_CA_PATH,
  databaseSsl,
  postgresPoolConfig
} from "./index.js";

const connection = {
  DATABASE_URL: "postgresql://example.invalid/database"
};

describe("shared PostgreSQL TLS configuration", () => {
  it("does not configure SSL when DB_SSL=false", () => {
    expect(postgresPoolConfig({ ...connection, DB_SSL: "false" }).ssl).toBeUndefined();
  });

  it("loads the CA bundle contents when DB_SSL=true", () => {
    const directory = mkdtempSync(path.join(tmpdir(), "ateno-rds-ca-"));
    const caPath = path.join(directory, "bundle.pem");
    const pem = "-----BEGIN CERTIFICATE-----\ntest-ca\n-----END CERTIFICATE-----\n";
    writeFileSync(caPath, pem);
    expect(databaseSsl({ DB_SSL: "true", DB_SSL_CA_PATH: caPath })).toEqual({
      ca: pem,
      rejectUnauthorized: true
    });
  });

  it("fails clearly with only the missing CA path", () => {
    const caPath = "/missing/ateno-rds-ca.pem";
    expect(() => databaseSsl({ DB_SSL: "true", DB_SSL_CA_PATH: caPath }))
      .toThrow(`Database TLS CA file is missing or unreadable: ${caPath}`);
  });

  it("uses the required production CA path by default", () => {
    expect(DEFAULT_RDS_CA_PATH).toBe("/app/certs/rds-global-bundle.pem");
  });

  it("is used by the API pool, migration runner, and worker", () => {
    const apiPool = readFileSync(
      new URL("../../api/src/database/pool.ts", import.meta.url), "utf8"
    );
    const migration = readFileSync(
      new URL("../../api/src/database/migrate.ts", import.meta.url), "utf8"
    );
    const worker = readFileSync(
      new URL("../../worker/src/index.ts", import.meta.url), "utf8"
    );
    expect(apiPool).toContain('from "@ateno/database-config"');
    expect(apiPool).toContain("postgresPoolConfig(process.env");
    expect(migration).toContain('from "./pool.js"');
    expect(worker).toContain('from "@ateno/database-config"');
    expect(worker).toContain("postgresPoolConfig(process.env");
  });
});
