ALTER TABLE business_invitations
  DROP CONSTRAINT IF EXISTS business_invitations_delivery_status_check;

ALTER TABLE business_invitations
  ADD CONSTRAINT business_invitations_delivery_status_check
  CHECK(delivery_status IN ('pending','sent','failed','logged','disabled'));

ALTER TABLE platform_admin_invitations
  DROP CONSTRAINT IF EXISTS platform_admin_invitations_delivery_status_check;

ALTER TABLE platform_admin_invitations
  ADD CONSTRAINT platform_admin_invitations_delivery_status_check
  CHECK(delivery_status IN ('pending','sent','failed','logged','disabled'));
