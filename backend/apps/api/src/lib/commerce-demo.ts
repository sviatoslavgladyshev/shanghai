/**
 * Fixed UUIDs inserted by migrations 012/013 and `database/seed.ts`.
 * Public discovery must never surface these as real listings.
 */
export const COMMERCE_DEMO_BUSINESS_IDS = [
  "10000000-0000-4000-8000-000000000001",
  "10000000-0000-4000-8000-000000000002",
] as const;

export const COMMERCE_DEMO_BUSINESS_ID_SQL = COMMERCE_DEMO_BUSINESS_IDS.map(
  (id) => `'${id}'::uuid`,
).join(", ");
