-- Map-based business onboarding: POI import metadata + claim status.
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS amap_poi_id text,
  ADD COLUMN IF NOT EXISTS import_source text NOT NULL DEFAULT 'manual',
  ADD COLUMN IF NOT EXISTS import_status text,
  ADD COLUMN IF NOT EXISTS claim_status text NOT NULL DEFAULT 'unclaimed',
  ADD COLUMN IF NOT EXISTS name_zh text,
  ADD COLUMN IF NOT EXISTS name_en text,
  ADD COLUMN IF NOT EXISTS address_zh text,
  ADD COLUMN IF NOT EXISTS province text,
  ADD COLUMN IF NOT EXISTS district text,
  ADD COLUMN IF NOT EXISTS township text,
  ADD COLUMN IF NOT EXISTS street text,
  ADD COLUMN IF NOT EXISTS street_number text,
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision,
  ADD COLUMN IF NOT EXISTS amap_latitude double precision,
  ADD COLUMN IF NOT EXISTS amap_longitude double precision,
  ADD COLUMN IF NOT EXISTS location_adjusted_by_owner boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS amap_category_name text,
  ADD COLUMN IF NOT EXISTS amap_type_code text,
  ADD COLUMN IF NOT EXISTS business_area text,
  ADD COLUMN IF NOT EXISTS postcode text,
  ADD COLUMN IF NOT EXISTS imported_at timestamptz,
  ADD COLUMN IF NOT EXISTS owner_confirmed_at timestamptz,
  ADD COLUMN IF NOT EXISTS import_raw_version text,
  ADD COLUMN IF NOT EXISTS claim_evidence jsonb NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE businesses
  DROP CONSTRAINT IF EXISTS businesses_import_source_check;
ALTER TABLE businesses
  ADD CONSTRAINT businesses_import_source_check
  CHECK (import_source IN ('amap', 'manual'));

ALTER TABLE businesses
  DROP CONSTRAINT IF EXISTS businesses_import_status_check;
ALTER TABLE businesses
  ADD CONSTRAINT businesses_import_status_check
  CHECK (import_status IS NULL OR import_status IN ('imported', 'owner_confirmed', 'modified'));

ALTER TABLE businesses
  DROP CONSTRAINT IF EXISTS businesses_claim_status_check;
ALTER TABLE businesses
  ADD CONSTRAINT businesses_claim_status_check
  CHECK (claim_status IN ('unclaimed', 'claim_pending', 'verified', 'rejected'));

-- One active listing per map POI; retired/suspended rows do not block re-claim.
CREATE UNIQUE INDEX IF NOT EXISTS businesses_amap_poi_active_uidx
  ON businesses (amap_poi_id)
  WHERE amap_poi_id IS NOT NULL AND status = 'ACTIVE';
