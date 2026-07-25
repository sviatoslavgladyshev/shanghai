ALTER TABLE business_invitations
  ADD COLUMN IF NOT EXISTS delivery_error_category text,
  ADD COLUMN IF NOT EXISTS send_attempt_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS provider_message_id text;

ALTER TABLE platform_admin_invitations
  ADD COLUMN IF NOT EXISTS delivery_status text NOT NULL DEFAULT 'pending'
    CHECK(delivery_status IN ('pending','sent','failed')),
  ADD COLUMN IF NOT EXISTS delivery_error_code text,
  ADD COLUMN IF NOT EXISTS delivery_error_category text,
  ADD COLUMN IF NOT EXISTS send_attempt_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS provider_message_id text;
