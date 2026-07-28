-- Opaque share tokens for public read-only booking/coupon viewers.
ALTER TABLE bookings
  ADD COLUMN IF NOT EXISTS share_token text,
  ADD COLUMN IF NOT EXISTS share_token_created_at timestamptz;

ALTER TABLE coupons
  ADD COLUMN IF NOT EXISTS share_token text,
  ADD COLUMN IF NOT EXISTS share_token_created_at timestamptz;

CREATE UNIQUE INDEX IF NOT EXISTS bookings_share_token_uidx
  ON bookings (share_token)
  WHERE share_token IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS coupons_share_token_uidx
  ON coupons (share_token)
  WHERE share_token IS NOT NULL;
