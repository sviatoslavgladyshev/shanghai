import { z } from "zod";

const databaseSchema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  DATABASE_URL: z.string().min(1).optional(),
  DB_HOST: z.string().min(1).optional(),
  DB_PORT: z.coerce.number().int().positive().default(5432),
  DB_NAME: z.string().min(1).default("ateno_china"),
  DB_USER: z.string().min(1).optional(),
  DB_PASSWORD: z.string().min(1).optional(),
  DB_SSL: z.coerce.boolean().default(false),
  DB_SSL_CA_PATH: z.string().min(1).default("/app/certs/rds-global-bundle.pem")
}).superRefine((value, context) => {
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

export type DatabaseConfig = z.infer<typeof databaseSchema>;
export const databaseConfig = databaseSchema.parse(process.env);
