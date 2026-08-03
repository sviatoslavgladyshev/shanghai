-- Multi-image business banner carousel + metro line numbers + review photos.

CREATE TABLE IF NOT EXISTS business_banners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  storage_key text NOT NULL UNIQUE,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS business_banners_business_idx
  ON business_banners(business_id, sort_order ASC, created_at ASC);

-- Backfill existing single banner_key into the carousel table.
INSERT INTO business_banners(business_id, storage_key, sort_order)
SELECT id, banner_key, 0
  FROM businesses
 WHERE banner_key IS NOT NULL
   AND btrim(banner_key) <> ''
ON CONFLICT (storage_key) DO NOTHING;

ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS metro_lines integer[] NOT NULL DEFAULT '{}';

CREATE TABLE IF NOT EXISTS business_review_photos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  review_id uuid NOT NULL REFERENCES business_reviews(id) ON DELETE CASCADE,
  storage_key text NOT NULL UNIQUE,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS business_review_photos_review_idx
  ON business_review_photos(review_id, sort_order ASC, created_at ASC);
