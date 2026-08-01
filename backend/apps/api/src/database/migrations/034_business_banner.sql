-- Business banner / cover image (S3 key, same pattern as logo_key).
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS banner_key text;
