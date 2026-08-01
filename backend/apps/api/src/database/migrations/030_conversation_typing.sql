-- Short-lived typing indicators for messenger (polled by clients).
CREATE TABLE IF NOT EXISTS conversation_typing (
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (conversation_id, user_id)
);

CREATE INDEX IF NOT EXISTS conversation_typing_updated_idx
  ON conversation_typing (updated_at);
