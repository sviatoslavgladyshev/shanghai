ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS category text,
  ADD COLUMN IF NOT EXISTS country_region text,
  ADD COLUMN IF NOT EXISTS city text,
  ADD COLUMN IF NOT EXISTS address text,
  ADD COLUMN IF NOT EXISTS contact_email citext,
  ADD COLUMN IF NOT EXISTS phone text,
  ADD COLUMN IF NOT EXISTS timezone text NOT NULL DEFAULT 'Asia/Shanghai',
  ADD COLUMN IF NOT EXISTS description text;

ALTER TABLE business_memberships
  ADD COLUMN IF NOT EXISTS business_role text,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
UPDATE business_memberships SET business_role=CASE role
  WHEN 'BUSINESS_OWNER' THEN 'owner'
  WHEN 'BUSINESS_MANAGER' THEN 'manager'
  WHEN 'BUSINESS_MEMBER' THEN 'staff'
  ELSE 'viewer' END
WHERE business_role IS NULL;
ALTER TABLE business_memberships ALTER COLUMN business_role SET NOT NULL;
ALTER TABLE business_memberships
  ADD CONSTRAINT business_memberships_role_check
    CHECK (business_role IN ('owner','admin','manager','staff','viewer')),
  ADD CONSTRAINT business_memberships_status_check
    CHECK (status IN ('active','inactive'));
CREATE INDEX IF NOT EXISTS business_memberships_user_active_idx
  ON business_memberships(user_id,business_id) WHERE status='active';
CREATE INDEX IF NOT EXISTS business_memberships_business_active_idx
  ON business_memberships(business_id,user_id) WHERE status='active';

CREATE TABLE business_invitations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  email_normalized citext NOT NULL,
  role text NOT NULL CHECK(role IN ('admin','manager','staff','viewer')),
  token_hash text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'pending'
    CHECK(status IN ('pending','accepted','revoked','expired')),
  invited_by_sub uuid NOT NULL REFERENCES users(id),
  expires_at timestamptz NOT NULL,
  accepted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX business_invitations_business_idx
  ON business_invitations(business_id,status,created_at DESC);
CREATE UNIQUE INDEX business_invitations_pending_email_idx
  ON business_invitations(business_id,email_normalized)
  WHERE status='pending';

CREATE TABLE platform_admins (
  user_sub uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK(role IN ('super_admin','support','reviewer')),
  status text NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive')),
  created_at timestamptz NOT NULL DEFAULT now(),
  created_by_sub uuid REFERENCES users(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE platform_audit_events (
  id bigserial PRIMARY KEY,
  actor_sub uuid REFERENCES users(id),
  actor_type text NOT NULL CHECK(actor_type IN ('user','platform_admin','system','bootstrap_cli')),
  business_id uuid REFERENCES businesses(id),
  target_user_sub uuid REFERENCES users(id),
  action text NOT NULL,
  reason text,
  metadata jsonb NOT NULL DEFAULT '{}',
  request_id text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX platform_audit_business_idx
  ON platform_audit_events(business_id,created_at DESC);
CREATE INDEX platform_audit_actor_idx
  ON platform_audit_events(actor_sub,created_at DESC);

CREATE OR REPLACE FUNCTION prevent_last_business_owner() RETURNS trigger AS $$
BEGIN
  IF OLD.business_role='owner' AND OLD.status='active'
     AND (TG_OP='DELETE' OR NEW.business_role<>'owner' OR NEW.status<>'active') THEN
    IF NOT EXISTS (
      SELECT 1 FROM business_memberships
       WHERE business_id=OLD.business_id AND business_role='owner'
         AND status='active' AND user_id<>OLD.user_id
    ) AND EXISTS (SELECT 1 FROM businesses WHERE id=OLD.business_id AND status='ACTIVE') THEN
      RAISE EXCEPTION 'cannot remove the last active business owner'
        USING ERRCODE='23514', CONSTRAINT='business_last_owner_required';
    END IF;
  END IF;
  RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END $$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS business_memberships_last_owner ON business_memberships;
CREATE TRIGGER business_memberships_last_owner
  BEFORE DELETE OR UPDATE OF business_role,status ON business_memberships
  FOR EACH ROW EXECUTE FUNCTION prevent_last_business_owner();
