CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TYPE user_role AS ENUM ('USER','BUSINESS_MEMBER','BUSINESS_MANAGER','BUSINESS_OWNER','MODERATOR','ADMIN');
CREATE TYPE account_status AS ENUM ('ACTIVE','SUSPENDED','DELETED');
CREATE TYPE moderation_status AS ENUM ('PENDING','APPROVED','REJECTED');
CREATE TYPE publication_status AS ENUM ('DRAFT','PUBLISHED','ARCHIVED');
CREATE TYPE claim_status AS ENUM ('PENDING','APPROVED','REJECTED','WITHDRAWN');

CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email citext UNIQUE NOT NULL,
  phone text UNIQUE,
  password_hash text,
  display_name text NOT NULL,
  avatar_key text,
  preferred_language text NOT NULL DEFAULT 'ru' CHECK (preferred_language IN ('ru','zh-Hans','en')),
  role user_role NOT NULL DEFAULT 'USER',
  status account_status NOT NULL DEFAULT 'ACTIVE',
  email_verified_at timestamptz,
  last_login_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);
CREATE TABLE sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  refresh_token_hash text NOT NULL UNIQUE,
  token_family uuid NOT NULL,
  device_info jsonb NOT NULL DEFAULT '{}',
  ip inet,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  replaced_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX sessions_user_active_idx ON sessions(user_id) WHERE revoked_at IS NULL;

CREATE TABLE categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id uuid REFERENCES categories(id),
  slug text UNIQUE NOT NULL,
  name_ru text NOT NULL,
  name_zh text NOT NULL,
  name_en text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0
);
CREATE TABLE places (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name_zh text NOT NULL, name_ru text, name_en text,
  address_zh text NOT NULL, address_ru text, address_en text,
  description_zh text, description_ru text, description_en text,
  latitude double precision NOT NULL CHECK(latitude BETWEEN -90 AND 90),
  longitude double precision NOT NULL CHECK(longitude BETWEEN -180 AND 180),
  location geography(Point,4326) GENERATED ALWAYS AS
    (ST_SetSRID(ST_MakePoint(longitude,latitude),4326)::geography) STORED,
  province text NOT NULL, city text NOT NULL, district text,
  amap_place_id text UNIQUE, phones text[] NOT NULL DEFAULT '{}', website text,
  price_level smallint CHECK(price_level BETWEEN 1 AND 4),
  verification_state moderation_status NOT NULL DEFAULT 'PENDING',
  publication_state publication_status NOT NULL DEFAULT 'DRAFT',
  source text NOT NULL DEFAULT 'INTERNAL',
  rating numeric(2,1) NOT NULL DEFAULT 0, review_count integer NOT NULL DEFAULT 0,
  search_text text NOT NULL DEFAULT '', aliases text[] NOT NULL DEFAULT '{}',
  last_synced_at timestamptz, verified_fields text[] NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX places_location_gix ON places USING gist(location);
CREATE INDEX places_search_trgm_idx ON places USING gin(search_text gin_trgm_ops);
CREATE INDEX places_city_idx ON places(city, publication_state);
CREATE TABLE place_categories (
  place_id uuid REFERENCES places(id) ON DELETE CASCADE,
  category_id uuid REFERENCES categories(id) ON DELETE CASCADE,
  PRIMARY KEY(place_id,category_id)
);
CREATE TABLE opening_hours (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), place_id uuid NOT NULL REFERENCES places(id) ON DELETE CASCADE,
  day_of_week smallint CHECK(day_of_week BETWEEN 0 AND 6), opens_at time, closes_at time,
  valid_date date, is_24_hours boolean NOT NULL DEFAULT false, is_closed boolean NOT NULL DEFAULT false,
  CHECK(valid_date IS NOT NULL OR day_of_week IS NOT NULL)
);
CREATE TABLE reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id),
  place_id uuid NOT NULL REFERENCES places(id) ON DELETE CASCADE, rating smallint NOT NULL CHECK(rating BETWEEN 1 AND 5),
  category_ratings jsonb NOT NULL DEFAULT '{}', body text, language text NOT NULL,
  visit_date date, moderation_state moderation_status NOT NULL DEFAULT 'PENDING',
  helpful_count integer NOT NULL DEFAULT 0, business_response text, idempotency_key text,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id,idempotency_key)
);
CREATE TABLE review_edits (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), review_id uuid NOT NULL REFERENCES reviews(id) ON DELETE CASCADE,
  editor_id uuid NOT NULL REFERENCES users(id), before_data jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE review_helpful (
  review_id uuid REFERENCES reviews(id) ON DELETE CASCADE, user_id uuid REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(review_id,user_id)
);
CREATE TABLE favorites (
  user_id uuid REFERENCES users(id) ON DELETE CASCADE, place_id uuid REFERENCES places(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(user_id,place_id)
);
CREATE TABLE collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name text NOT NULL, description text, privacy text NOT NULL DEFAULT 'PRIVATE',
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE collection_places (
  collection_id uuid REFERENCES collections(id) ON DELETE CASCADE,
  place_id uuid REFERENCES places(id) ON DELETE CASCADE, sort_order integer NOT NULL,
  PRIMARY KEY(collection_id,place_id)
);
CREATE TABLE businesses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), legal_name text NOT NULL, public_name text NOT NULL,
  status account_status NOT NULL DEFAULT 'ACTIVE', verification_state moderation_status NOT NULL DEFAULT 'PENDING',
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE business_memberships (
  business_id uuid REFERENCES businesses(id) ON DELETE CASCADE, user_id uuid REFERENCES users(id) ON DELETE CASCADE,
  role user_role NOT NULL, invitation_state text NOT NULL DEFAULT 'PENDING', created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(business_id,user_id)
);
CREATE TABLE place_claims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), place_id uuid NOT NULL REFERENCES places(id),
  business_id uuid NOT NULL REFERENCES businesses(id), claimant_id uuid NOT NULL REFERENCES users(id),
  evidence jsonb NOT NULL, status claim_status NOT NULL DEFAULT 'PENDING', moderator_notes text,
  decided_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE offers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  place_id uuid NOT NULL REFERENCES places(id), title jsonb NOT NULL, description jsonb NOT NULL,
  starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL, terms jsonb NOT NULL DEFAULT '{}',
  publication_state publication_status NOT NULL DEFAULT 'DRAFT', created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), reporter_id uuid REFERENCES users(id),
  entity_type text NOT NULL, entity_id uuid NOT NULL, reason text NOT NULL, details text,
  status moderation_status NOT NULL DEFAULT 'PENDING', created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE media (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid REFERENCES users(id), entity_type text NOT NULL,
  entity_id uuid NOT NULL, storage_key text UNIQUE NOT NULL, mime_type text NOT NULL, size_bytes bigint NOT NULL,
  width integer, height integer, blur_hash text, moderation_state moderation_status NOT NULL DEFAULT 'PENDING',
  sort_order integer NOT NULL DEFAULT 0, upload_completed_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE translations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), entity_type text NOT NULL, entity_id uuid NOT NULL,
  source_language text NOT NULL, target_language text NOT NULL, source_hash text NOT NULL,
  translated_text text NOT NULL, provider text NOT NULL, human_reviewed boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(entity_type,entity_id,target_language,source_hash)
);
CREATE TABLE audit_logs (
  id bigserial PRIMARY KEY, actor_id uuid REFERENCES users(id), action text NOT NULL,
  entity_type text NOT NULL, entity_id text NOT NULL, before_summary jsonb, after_summary jsonb,
  ip inet, request_id text, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE consents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  document_type text NOT NULL, version text NOT NULL, granted_at timestamptz NOT NULL, revoked_at timestamptz
);
CREATE TABLE idempotency_records (
  actor_id uuid NOT NULL, key text NOT NULL, scope text NOT NULL, response_status integer NOT NULL,
  response_body jsonb NOT NULL, expires_at timestamptz NOT NULL, PRIMARY KEY(actor_id,key,scope)
);
