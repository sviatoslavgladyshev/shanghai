-- Discovery engagement events + daily aggregates for adaptive ranking / analytics.

ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS engagement_score numeric(12,4) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS velocity_7d numeric(12,4) NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS discovery_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  event_type text NOT NULL CHECK (event_type IN (
    'impression', 'click', 'favorite', 'like', 'review', 'booking_start', 'message_start'
  )),
  surface text NOT NULL DEFAULT 'unknown' CHECK (char_length(surface) BETWEEN 1 AND 64),
  session_id text CHECK (session_id IS NULL OR char_length(session_id) BETWEEN 1 AND 128),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS discovery_events_business_created_idx
  ON discovery_events(business_id, created_at DESC);
CREATE INDEX IF NOT EXISTS discovery_events_created_idx
  ON discovery_events(created_at DESC);
CREATE INDEX IF NOT EXISTS discovery_events_type_created_idx
  ON discovery_events(event_type, created_at DESC);

CREATE TABLE IF NOT EXISTS business_engagement_daily (
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  day date NOT NULL,
  impressions integer NOT NULL DEFAULT 0,
  clicks integer NOT NULL DEFAULT 0,
  converts integer NOT NULL DEFAULT 0,
  uniques integer NOT NULL DEFAULT 0,
  PRIMARY KEY (business_id, day)
);

CREATE INDEX IF NOT EXISTS business_engagement_daily_day_idx
  ON business_engagement_daily(day DESC);
