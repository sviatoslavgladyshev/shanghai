-- Messenger / social contact channels for business profiles.
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS telegram_handle text,
  ADD COLUMN IF NOT EXISTS whatsapp_number text,
  ADD COLUMN IF NOT EXISTS wechat_id text;
