-- Flexible business catalogs: menus, products, treatments, custom lists.
CREATE TABLE IF NOT EXISTS business_catalogs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('MENU','PRODUCTS','TREATMENTS','SERVICES_LIST','CUSTOM')),
  title jsonb NOT NULL DEFAULT '{}'::jsonb,
  description jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','ARCHIVED')),
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS business_catalogs_business_idx
  ON business_catalogs(business_id, status, sort_order);

CREATE TABLE IF NOT EXISTS catalog_sections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  catalog_id uuid NOT NULL REFERENCES business_catalogs(id) ON DELETE CASCADE,
  title jsonb NOT NULL DEFAULT '{}'::jsonb,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS catalog_sections_catalog_idx
  ON catalog_sections(catalog_id, sort_order);

CREATE TABLE IF NOT EXISTS catalog_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  section_id uuid NOT NULL REFERENCES catalog_sections(id) ON DELETE CASCADE,
  title jsonb NOT NULL DEFAULT '{}'::jsonb,
  description jsonb NOT NULL DEFAULT '{}'::jsonb,
  price_minor integer,
  currency text NOT NULL DEFAULT 'CNY',
  image_media_id uuid REFERENCES media(id) ON DELETE SET NULL,
  tags text[] NOT NULL DEFAULT '{}',
  is_available boolean NOT NULL DEFAULT true,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS catalog_items_section_idx
  ON catalog_items(section_id, sort_order);

-- Tracks AI extraction runs from uploaded menu/product photos.
CREATE TABLE IF NOT EXISTS catalog_parse_jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  catalog_id uuid NOT NULL REFERENCES business_catalogs(id) ON DELETE CASCADE,
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','RUNNING','SUCCEEDED','FAILED')),
  source_media_ids uuid[] NOT NULL DEFAULT '{}',
  model text,
  raw_response jsonb,
  error_message text,
  created_by uuid REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  finished_at timestamptz
);
CREATE INDEX IF NOT EXISTS catalog_parse_jobs_catalog_idx
  ON catalog_parse_jobs(catalog_id, created_at DESC);
