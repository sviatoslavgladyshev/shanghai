ALTER TABLE business_locations
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision,
  ADD COLUMN IF NOT EXISTS amap_place_id text;

CREATE INDEX IF NOT EXISTS business_locations_geo_idx
  ON business_locations (business_id)
  WHERE deleted_at IS NULL AND latitude IS NOT NULL AND longitude IS NOT NULL;
