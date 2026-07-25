import pg from "pg";
import { postgresPoolConfig } from "@ateno/database-config";
import { databaseConfig } from "../config/database.js";

export const pool = new pg.Pool(postgresPoolConfig(process.env, {
  max: databaseConfig.NODE_ENV === "production" ? 20 : 10,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 5_000,
  statement_timeout: 10_000
}));

export async function inTransaction<T>(
  work: (client: pg.PoolClient) => Promise<T>
): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await work(client);
    await client.query("COMMIT");
    return result;
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}
