-- Per-side inbox preferences (pin / archive / hide) for customer and business chats.
CREATE TABLE IF NOT EXISTS conversation_inbox_state (
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  owner_key text NOT NULL,
  pinned_at timestamptz NULL,
  archived_at timestamptz NULL,
  hidden_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (conversation_id, owner_key)
);

CREATE INDEX IF NOT EXISTS conversation_inbox_state_owner_idx
  ON conversation_inbox_state (owner_key, pinned_at DESC NULLS LAST, archived_at, hidden_at);
