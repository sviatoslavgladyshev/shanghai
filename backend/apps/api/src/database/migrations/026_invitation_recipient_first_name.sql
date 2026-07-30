ALTER TABLE business_invitations
  ADD COLUMN IF NOT EXISTS recipient_first_name text;
