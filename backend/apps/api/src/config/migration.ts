import { z } from "zod";

const schema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  LOG_LEVEL: z.string().default("info"),
  MIGRATION_ADVISORY_LOCK_KEY: z.coerce.number().int().default(729545760730)
});

export type MigrationConfig = z.infer<typeof schema>;
export const migrationConfig = schema.parse(process.env);
