-- Business logo storage key (S3 object referenced like users.avatar_key).
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS logo_key text;
