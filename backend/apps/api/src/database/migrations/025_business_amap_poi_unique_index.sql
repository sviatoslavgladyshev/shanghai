-- Fraud prevention: one AMap POI can be linked to at most one business (for source='amap').
-- This prevents recreating the same listing multiple times.

DROP INDEX IF EXISTS businesses_amap_poi_active_uidx;

CREATE UNIQUE INDEX IF NOT EXISTS businesses_amap_poi_uidx
  ON businesses (amap_poi_id)
  WHERE amap_poi_id IS NOT NULL AND import_source = 'amap';

