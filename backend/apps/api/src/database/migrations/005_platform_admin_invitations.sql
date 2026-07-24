CREATE TABLE platform_admin_invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email_normalized citext NOT NULL,
  role text NOT NULL CHECK(role IN ('super_admin','support','reviewer')),
  status text NOT NULL DEFAULT 'pending'
    CHECK(status IN ('pending','accepted','revoked','expired')),
  token_hash text NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  invited_by_sub uuid NOT NULL REFERENCES users(id),
  accepted_by_sub uuid REFERENCES users(id),
  accepted_at timestamptz,
  revoked_at timestamptz,
  last_sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX platform_admin_invitations_status_idx
  ON platform_admin_invitations(status, created_at DESC);

CREATE UNIQUE INDEX platform_admin_invitations_pending_email_idx
  ON platform_admin_invitations(email_normalized)
  WHERE status='pending';

CREATE OR REPLACE FUNCTION prevent_last_platform_super_admin() RETURNS trigger AS $$
BEGIN
  IF OLD.role='super_admin' AND OLD.status='active'
     AND (
       TG_OP='DELETE'
       OR NEW.role<>'super_admin'
       OR NEW.status<>'active'
     ) THEN
    IF NOT EXISTS (
      SELECT 1 FROM platform_admins
      WHERE user_sub<>OLD.user_sub
        AND role='super_admin'
        AND status='active'
    ) THEN
      RAISE EXCEPTION 'cannot remove or demote the last active super admin'
        USING ERRCODE='23514', CONSTRAINT='platform_admin_last_super_admin_required';
    END IF;
  END IF;
  RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS platform_admins_last_super_admin ON platform_admins;
CREATE TRIGGER platform_admins_last_super_admin
  BEFORE DELETE OR UPDATE OF role,status ON platform_admins
  FOR EACH ROW EXECUTE FUNCTION prevent_last_platform_super_admin();
