-- Business-to-business conversations (suppliers, partners).
ALTER TABLE conversations
  ADD COLUMN IF NOT EXISTS kind text NOT NULL DEFAULT 'CUSTOMER',
  ADD COLUMN IF NOT EXISTS peer_business_id uuid REFERENCES businesses(id),
  ADD COLUMN IF NOT EXISTS peer_business_last_read_at timestamptz;

ALTER TABLE conversations
  DROP CONSTRAINT IF EXISTS conversations_kind_check;
ALTER TABLE conversations
  ADD CONSTRAINT conversations_kind_check CHECK (kind IN ('CUSTOMER','B2B'));

ALTER TABLE conversations ALTER COLUMN customer_id DROP NOT NULL;

ALTER TABLE conversations
  DROP CONSTRAINT IF EXISTS conversations_kind_parties;
ALTER TABLE conversations
  ADD CONSTRAINT conversations_kind_parties CHECK (
    (kind = 'CUSTOMER' AND customer_id IS NOT NULL AND peer_business_id IS NULL)
    OR (
      kind = 'B2B'
      AND customer_id IS NULL
      AND peer_business_id IS NOT NULL
      AND peer_business_id <> business_id
    )
  );

CREATE INDEX IF NOT EXISTS conversations_peer_business_idx
  ON conversations(peer_business_id, last_message_at DESC)
  WHERE kind = 'B2B';

ALTER TABLE messages
  ADD COLUMN IF NOT EXISTS sender_business_id uuid REFERENCES businesses(id);
