-- Soft-delete tombstones stay queryable; encryption is applied in the API layer.
ALTER TABLE messages
  ADD COLUMN IF NOT EXISTS encryption_version smallint NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS messages_conversation_deleted_idx
  ON messages(conversation_id, sequence_number DESC)
  WHERE deleted_at IS NULL;
