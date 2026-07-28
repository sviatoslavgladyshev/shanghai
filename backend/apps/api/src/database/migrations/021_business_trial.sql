-- Business trial + required onboarding completion.
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS trial_started_at timestamptz,
  ADD COLUMN IF NOT EXISTS trial_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS onboarding_required_completed_at timestamptz;

CREATE INDEX IF NOT EXISTS businesses_trial_ends_at_idx
  ON businesses (trial_ends_at)
  WHERE trial_started_at IS NOT NULL;
