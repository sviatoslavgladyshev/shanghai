-- Consumer onboarding profile: destination city + interest categories.

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS destination_city text
    CHECK (destination_city IS NULL OR char_length(destination_city) BETWEEN 1 AND 80),
  ADD COLUMN IF NOT EXISTS interested_categories text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS onboarding_completed_at timestamptz;
