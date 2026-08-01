-- Unified business posts: announcements, events, and promo creatives.
CREATE TABLE IF NOT EXISTS business_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('announcement', 'event', 'promo')),
  title text NOT NULL,
  body text NOT NULL DEFAULT '',
  image_key text,
  link_url text,
  starts_at timestamptz,
  ends_at timestamptz,
  location_text text,
  status text NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'published', 'archived')),
  published_at timestamptz,
  priority int NOT NULL DEFAULT 0,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS business_posts_business_idx
  ON business_posts (business_id, status, published_at DESC NULLS LAST);

CREATE INDEX IF NOT EXISTS business_posts_feed_idx
  ON business_posts (status, published_at DESC NULLS LAST)
  WHERE status = 'published';
