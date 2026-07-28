-- Retire migration-seeded demo businesses from public discovery.
-- Local/UI fixtures remain available via `npm run db:seed` (sets status back to ACTIVE).

UPDATE businesses
SET status = 'DELETED',
    updated_at = now()
WHERE id IN (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
);

UPDATE coupons
SET active = false,
    status = 'DISABLED',
    updated_at = now()
WHERE business_id IN (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
)
  AND deleted_at IS NULL;

UPDATE services
SET active = false,
    deleted_at = coalesce(deleted_at, now()),
    updated_at = now()
WHERE business_id IN (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
)
  AND deleted_at IS NULL;

UPDATE business_locations
SET active = false,
    deleted_at = coalesce(deleted_at, now()),
    updated_at = now()
WHERE business_id IN (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
)
  AND deleted_at IS NULL;

UPDATE business_catalogs
SET status = 'ARCHIVED',
    updated_at = now()
WHERE business_id IN (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
)
  AND status = 'PUBLISHED';
