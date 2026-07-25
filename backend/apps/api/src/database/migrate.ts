import { readFile, readdir } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { migrationConfig } from "../config/migration.js";
import { pool } from "./pool.js";

const here = path.dirname(fileURLToPath(import.meta.url));
const migrationsDir = path.join(here, "migrations");
await pool.query("SELECT pg_advisory_lock($1)", [migrationConfig.MIGRATION_ADVISORY_LOCK_KEY]);
await pool.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
  name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now()
)`);
for (const name of (await readdir(migrationsDir)).filter((x) => x.endsWith(".sql")).sort()) {
  const exists = await pool.query("SELECT 1 FROM schema_migrations WHERE name=$1", [name]);
  if (exists.rowCount) continue;
  const sql = await readFile(path.join(migrationsDir, name), "utf8");
  await pool.query("BEGIN");
  try {
    await pool.query(sql);
    await pool.query("INSERT INTO schema_migrations(name) VALUES($1)", [name]);
    await pool.query("COMMIT");
    console.log(JSON.stringify({ event: "migration_applied", name }));
  } catch (error) {
    await pool.query("ROLLBACK");
    throw error;
  }
}
await pool.query("SELECT pg_advisory_unlock($1)", [migrationConfig.MIGRATION_ADVISORY_LOCK_KEY]);
await pool.end();
