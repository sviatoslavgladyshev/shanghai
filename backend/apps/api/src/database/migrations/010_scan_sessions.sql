CREATE TABLE IF NOT EXISTS scan_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  created_by uuid NOT NULL REFERENCES users(id),
  token text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','CLOSED')),
  last_payload text,
  last_scanned_at timestamptz,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS scan_sessions_business_idx
  ON scan_sessions(business_id, created_at DESC);
CREATE INDEX IF NOT EXISTS scan_sessions_token_idx
  ON scan_sessions(token) WHERE status = 'OPEN';
