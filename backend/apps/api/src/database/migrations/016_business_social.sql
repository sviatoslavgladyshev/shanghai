-- Consumer likes/favorites/reviews + B2B peer likes/reviews on commerce businesses.

ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS like_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS rating numeric(2,1) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS review_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS peer_like_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS peer_rating numeric(2,1) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS peer_review_count integer NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS business_likes (
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, business_id)
);
CREATE INDEX IF NOT EXISTS business_likes_business_idx ON business_likes(business_id);

CREATE TABLE IF NOT EXISTS business_favorites (
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, business_id)
);
CREATE INDEX IF NOT EXISTS business_favorites_business_idx ON business_favorites(business_id);

CREATE TABLE IF NOT EXISTS business_reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  body text,
  language text NOT NULL DEFAULT 'ru',
  moderation_state moderation_status NOT NULL DEFAULT 'APPROVED',
  idempotency_key text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, business_id),
  UNIQUE (user_id, idempotency_key)
);
CREATE INDEX IF NOT EXISTS business_reviews_business_idx
  ON business_reviews(business_id, created_at DESC)
  WHERE moderation_state = 'APPROVED';

CREATE TABLE IF NOT EXISTS business_peer_likes (
  reviewer_business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  subject_business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  author_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (reviewer_business_id, subject_business_id),
  CHECK (reviewer_business_id <> subject_business_id)
);
CREATE INDEX IF NOT EXISTS business_peer_likes_subject_idx
  ON business_peer_likes(subject_business_id);

CREATE TABLE IF NOT EXISTS business_peer_reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reviewer_business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  subject_business_id uuid NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
  author_user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  body text,
  language text NOT NULL DEFAULT 'ru',
  moderation_state moderation_status NOT NULL DEFAULT 'APPROVED',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (reviewer_business_id, subject_business_id),
  CHECK (reviewer_business_id <> subject_business_id)
);
CREATE INDEX IF NOT EXISTS business_peer_reviews_subject_idx
  ON business_peer_reviews(subject_business_id, created_at DESC)
  WHERE moderation_state = 'APPROVED';

-- Demo seed: consumer like + review on tea house (idempotent).
INSERT INTO users(id, email, display_name, email_verified_at)
VALUES (
  '00000000-0000-4000-8000-000000000001',
  'demo-traveler@ateno.local',
  'Demo Traveler',
  now()
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO business_likes(user_id, business_id)
VALUES (
  '00000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001'
)
ON CONFLICT DO NOTHING;

INSERT INTO business_reviews(user_id, business_id, rating, body, language, moderation_state, idempotency_key)
VALUES (
  '00000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000001',
  5,
  'Отличный чайный дом — спокойно и вкусно.',
  'ru',
  'APPROVED',
  'seed-business-review-tea'
)
ON CONFLICT DO NOTHING;

UPDATE businesses b SET
  like_count = (SELECT count(*)::int FROM business_likes l WHERE l.business_id = b.id),
  review_count = (
    SELECT count(*)::int FROM business_reviews r
     WHERE r.business_id = b.id AND r.moderation_state = 'APPROVED'
  ),
  rating = coalesce((
    SELECT round(avg(r.rating)::numeric, 1) FROM business_reviews r
     WHERE r.business_id = b.id AND r.moderation_state = 'APPROVED'
  ), 0)
WHERE b.id = '10000000-0000-4000-8000-000000000001';
