ALTER TABLE business_invitations
  ADD COLUMN IF NOT EXISTS personal_message text,
  ADD COLUMN IF NOT EXISTS revoked_at timestamptz,
  ADD COLUMN IF NOT EXISTS last_sent_at timestamptz,
  ADD COLUMN IF NOT EXISTS delivery_status text NOT NULL DEFAULT 'pending'
    CHECK(delivery_status IN ('pending','sent','failed')),
  ADD COLUMN IF NOT EXISTS delivery_error_code text;

CREATE INDEX IF NOT EXISTS business_invitations_email_status_idx
  ON business_invitations(email_normalized,status,expires_at);

ALTER TABLE platform_audit_events
  ADD COLUMN IF NOT EXISTS actor_role text,
  ADD COLUMN IF NOT EXISTS target_email citext,
  ADD COLUMN IF NOT EXISTS previous_state jsonb,
  ADD COLUMN IF NOT EXISTS new_state jsonb;
