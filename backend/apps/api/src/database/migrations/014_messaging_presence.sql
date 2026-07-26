-- Presence + richer messaging metadata for production messenger.
CREATE TABLE IF NOT EXISTS user_presence (
  user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  is_online boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS user_presence_online_idx
  ON user_presence(is_online, last_seen_at DESC);

-- Allow voice / video attachments (size capped in API).
ALTER TABLE message_attachments
  DROP CONSTRAINT IF EXISTS message_attachments_mime_type_check;

-- Keep edited body history lightly for audits (optional column).
ALTER TABLE messages
  ADD COLUMN IF NOT EXISTS edit_version integer NOT NULL DEFAULT 0;
