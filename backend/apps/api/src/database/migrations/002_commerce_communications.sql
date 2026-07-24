CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TYPE booking_status AS ENUM (
  'PENDING','CONFIRMED','CHECKED_IN','COMPLETED',
  'CANCELLED_BY_CUSTOMER','CANCELLED_BY_BUSINESS','REJECTED','NO_SHOW','EXPIRED'
);
CREATE TYPE coupon_type AS ENUM (
  'PERCENTAGE_DISCOUNT','FIXED_AMOUNT_DISCOUNT','FREE_ITEM','FREE_SERVICE',
  'BUY_ONE_GET_ONE','FIRST_BOOKING_DISCOUNT','NEW_CUSTOMER_DISCOUNT',
  'MINIMUM_SPEND_DISCOUNT','SERVICE_SPECIFIC_DISCOUNT',
  'LOCATION_SPECIFIC_DISCOUNT','TIME_LIMITED_OFFER'
);
CREATE TYPE coupon_status AS ENUM ('DRAFT','SCHEDULED','ACTIVE','PAUSED','EXPIRED','EXHAUSTED','DISABLED');
CREATE TYPE conversation_status AS ENUM ('OPEN','AWAITING_BUSINESS','AWAITING_CUSTOMER','RESOLVED','CLOSED','BLOCKED');
CREATE TYPE notification_channel AS ENUM ('IN_APP','IOS_PUSH','ANDROID_PUSH','WEB_PUSH','EMAIL','SMS','WECHAT');

CREATE TABLE customer_profiles (
  user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  phone text, default_timezone text NOT NULL DEFAULT 'Asia/Shanghai',
  marketing_consent boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE business_locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id),
  place_id uuid REFERENCES places(id),
  name text NOT NULL, timezone text NOT NULL DEFAULT 'Asia/Shanghai',
  address text NOT NULL, capacity integer CHECK(capacity > 0),
  slot_interval_minutes integer NOT NULL DEFAULT 30 CHECK(slot_interval_minutes BETWEEN 5 AND 240),
  advance_booking_minutes integer NOT NULL DEFAULT 60 CHECK(advance_booking_minutes >= 0),
  max_advance_days integer NOT NULL DEFAULT 90 CHECK(max_advance_days BETWEEN 1 AND 730),
  active boolean NOT NULL DEFAULT true, deleted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX business_locations_business_idx ON business_locations(business_id) WHERE deleted_at IS NULL;

CREATE TABLE staff_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id),
  location_id uuid REFERENCES business_locations(id),
  user_id uuid REFERENCES users(id),
  display_name text NOT NULL, role text NOT NULL DEFAULT 'STAFF',
  active boolean NOT NULL DEFAULT true, deleted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX staff_business_location_idx ON staff_members(business_id,location_id) WHERE deleted_at IS NULL;

CREATE TABLE service_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  name jsonb NOT NULL, sort_order integer NOT NULL DEFAULT 0, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses(id),
  category_id uuid REFERENCES service_categories(id),
  name jsonb NOT NULL, description jsonb NOT NULL DEFAULT '{}',
  duration_minutes integer NOT NULL CHECK(duration_minutes BETWEEN 5 AND 1440),
  buffer_before_minutes integer NOT NULL DEFAULT 0 CHECK(buffer_before_minutes >= 0),
  buffer_after_minutes integer NOT NULL DEFAULT 0 CHECK(buffer_after_minutes >= 0),
  price_minor bigint NOT NULL DEFAULT 0 CHECK(price_minor >= 0),
  currency char(3) NOT NULL DEFAULT 'CNY',
  maximum_participants integer NOT NULL DEFAULT 1 CHECK(maximum_participants > 0),
  requires_staff boolean NOT NULL DEFAULT false,
  advance_booking_minutes integer NOT NULL DEFAULT 0 CHECK(advance_booking_minutes >= 0),
  cancellation_deadline_minutes integer NOT NULL DEFAULT 0 CHECK(cancellation_deadline_minutes >= 0),
  active boolean NOT NULL DEFAULT true, deleted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX services_business_idx ON services(business_id,active) WHERE deleted_at IS NULL;
CREATE TABLE service_locations (
  service_id uuid REFERENCES services(id) ON DELETE CASCADE,
  location_id uuid REFERENCES business_locations(id) ON DELETE CASCADE,
  PRIMARY KEY(service_id,location_id)
);
CREATE TABLE service_staff (
  service_id uuid REFERENCES services(id) ON DELETE CASCADE,
  staff_id uuid REFERENCES staff_members(id) ON DELETE CASCADE,
  PRIMARY KEY(service_id,staff_id)
);

CREATE TABLE business_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), location_id uuid NOT NULL REFERENCES business_locations(id) ON DELETE CASCADE,
  weekday smallint NOT NULL CHECK(weekday BETWEEN 0 AND 6),
  opens_at time NOT NULL, closes_at time NOT NULL, capacity integer CHECK(capacity > 0),
  UNIQUE(location_id,weekday,opens_at)
);
CREATE TABLE special_business_hours (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), location_id uuid NOT NULL REFERENCES business_locations(id) ON DELETE CASCADE,
  local_date date NOT NULL, opens_at time, closes_at time, closed boolean NOT NULL DEFAULT false,
  capacity integer CHECK(capacity > 0), UNIQUE(location_id,local_date)
);
CREATE TABLE staff_schedules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), staff_id uuid NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  weekday smallint CHECK(weekday BETWEEN 0 AND 6), local_date date,
  starts_at time NOT NULL, ends_at time NOT NULL, break_ranges jsonb NOT NULL DEFAULT '[]',
  CHECK(weekday IS NOT NULL OR local_date IS NOT NULL)
);
CREATE TABLE availability_blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), location_id uuid NOT NULL REFERENCES business_locations(id),
  staff_id uuid REFERENCES staff_members(id), starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL,
  reason text, CHECK(ends_at > starts_at)
);

CREATE TABLE cancellation_policies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  location_id uuid REFERENCES business_locations(id), deadline_minutes integer NOT NULL DEFAULT 0,
  terms jsonb NOT NULL DEFAULT '{}', active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid NOT NULL REFERENCES users(id), business_id uuid NOT NULL REFERENCES businesses(id),
  location_id uuid NOT NULL REFERENCES business_locations(id), service_id uuid REFERENCES services(id),
  staff_id uuid REFERENCES staff_members(id), starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL,
  timezone text NOT NULL, party_size integer NOT NULL DEFAULT 1 CHECK(party_size > 0),
  customer_name text NOT NULL, customer_phone text, customer_email text,
  language_preference text NOT NULL DEFAULT 'ru', special_requests text,
  source text NOT NULL DEFAULT 'MOBILE', status booking_status NOT NULL DEFAULT 'PENDING',
  confirmation_code text NOT NULL UNIQUE, cancellation_reason text,
  subtotal_minor bigint NOT NULL CHECK(subtotal_minor >= 0),
  discount_minor bigint NOT NULL DEFAULT 0 CHECK(discount_minor >= 0),
  total_minor bigint NOT NULL CHECK(total_minor >= 0), currency char(3) NOT NULL,
  coupon_id uuid, idempotency_key text NOT NULL, deleted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(ends_at > starts_at), CHECK(total_minor = subtotal_minor - discount_minor),
  UNIQUE(customer_id,idempotency_key)
);
CREATE INDEX bookings_business_idx ON bookings(business_id,starts_at);
CREATE INDEX bookings_location_idx ON bookings(location_id,starts_at);
CREATE INDEX bookings_service_idx ON bookings(service_id,starts_at);
CREATE INDEX bookings_staff_idx ON bookings(staff_id,starts_at);
CREATE INDEX bookings_customer_idx ON bookings(customer_id,starts_at DESC);
CREATE INDEX bookings_status_idx ON bookings(status,starts_at);
ALTER TABLE bookings ADD CONSTRAINT no_staff_double_booking
  EXCLUDE USING gist (
    staff_id WITH =,
    tstzrange(starts_at,ends_at,'[)') WITH &&
  ) WHERE (staff_id IS NOT NULL AND status IN ('PENDING','CONFIRMED','CHECKED_IN'));

CREATE TABLE booking_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), booking_id uuid NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  service_id uuid REFERENCES services(id), description jsonb NOT NULL, quantity integer NOT NULL CHECK(quantity > 0),
  unit_amount_minor bigint NOT NULL CHECK(unit_amount_minor >= 0), total_amount_minor bigint NOT NULL CHECK(total_amount_minor >= 0)
);
CREATE TABLE booking_status_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), booking_id uuid NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  previous_status booking_status, next_status booking_status NOT NULL, actor_id uuid REFERENCES users(id),
  actor_role text NOT NULL, reason text, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX booking_history_idx ON booking_status_history(booking_id,created_at);
CREATE TABLE booking_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), booking_id uuid NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES users(id), body text NOT NULL, internal boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE no_show_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), booking_id uuid UNIQUE NOT NULL REFERENCES bookings(id),
  recorded_by uuid NOT NULL REFERENCES users(id), notes text, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE waitlist_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), customer_id uuid NOT NULL REFERENCES users(id),
  business_id uuid NOT NULL REFERENCES businesses(id), location_id uuid NOT NULL REFERENCES business_locations(id),
  service_id uuid REFERENCES services(id), preferred_date date NOT NULL, party_size integer NOT NULL DEFAULT 1,
  status text NOT NULL DEFAULT 'WAITING', expires_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(customer_id,location_id,service_id,preferred_date)
);

CREATE TABLE coupon_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  name text NOT NULL, status coupon_status NOT NULL DEFAULT 'DRAFT',
  starts_at timestamptz, ends_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE coupons (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  campaign_id uuid REFERENCES coupon_campaigns(id), title jsonb NOT NULL, description jsonb NOT NULL DEFAULT '{}',
  terms jsonb NOT NULL DEFAULT '{}', type coupon_type NOT NULL, status coupon_status NOT NULL DEFAULT 'DRAFT',
  code citext UNIQUE, discount_percentage numeric(5,2), discount_minor bigint, currency char(3),
  minimum_spend_minor bigint NOT NULL DEFAULT 0, maximum_discount_minor bigint,
  total_redemption_limit integer, per_customer_limit integer NOT NULL DEFAULT 1,
  starts_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
  requires_claim boolean NOT NULL DEFAULT false, auto_apply boolean NOT NULL DEFAULT false,
  first_booking_only boolean NOT NULL DEFAULT false, new_customer_only boolean NOT NULL DEFAULT false,
  combinable boolean NOT NULL DEFAULT false, applicable_days smallint[],
  applicable_start_time time, applicable_end_time time, active boolean NOT NULL DEFAULT false,
  deleted_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK(expires_at > starts_at), CHECK(discount_percentage BETWEEN 0 AND 100)
);
CREATE INDEX coupons_business_status_idx ON coupons(business_id,status,starts_at,expires_at) WHERE deleted_at IS NULL;
CREATE TABLE coupon_locations (
  coupon_id uuid REFERENCES coupons(id) ON DELETE CASCADE, location_id uuid REFERENCES business_locations(id) ON DELETE CASCADE,
  PRIMARY KEY(coupon_id,location_id)
);
CREATE TABLE coupon_services (
  coupon_id uuid REFERENCES coupons(id) ON DELETE CASCADE, service_id uuid REFERENCES services(id) ON DELETE CASCADE,
  PRIMARY KEY(coupon_id,service_id)
);
CREATE TABLE customer_coupons (
  coupon_id uuid REFERENCES coupons(id) ON DELETE CASCADE, customer_id uuid REFERENCES users(id) ON DELETE CASCADE,
  claimed_at timestamptz NOT NULL DEFAULT now(), status text NOT NULL DEFAULT 'CLAIMED',
  PRIMARY KEY(coupon_id,customer_id)
);
CREATE TABLE coupon_redemptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), coupon_id uuid NOT NULL REFERENCES coupons(id),
  customer_id uuid NOT NULL REFERENCES users(id), booking_id uuid UNIQUE REFERENCES bookings(id),
  business_id uuid NOT NULL REFERENCES businesses(id), discount_minor bigint NOT NULL,
  status text NOT NULL DEFAULT 'REDEEMED', redeemed_at timestamptz NOT NULL DEFAULT now(),
  reversed_at timestamptz, reversal_reason text
);
CREATE INDEX coupon_redemption_limits_idx ON coupon_redemptions(coupon_id,customer_id,status);
ALTER TABLE bookings ADD CONSTRAINT bookings_coupon_fk FOREIGN KEY(coupon_id) REFERENCES coupons(id);

CREATE TABLE conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), business_id uuid NOT NULL REFERENCES businesses(id),
  location_id uuid REFERENCES business_locations(id), customer_id uuid NOT NULL REFERENCES users(id),
  booking_id uuid REFERENCES bookings(id), coupon_id uuid REFERENCES coupons(id), subject text,
  category text NOT NULL DEFAULT 'GENERAL_INQUIRY', status conversation_status NOT NULL DEFAULT 'OPEN',
  assigned_staff_id uuid REFERENCES staff_members(id), last_message_at timestamptz,
  customer_last_read_at timestamptz, business_last_read_at timestamptz,
  closed_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX conversations_customer_idx ON conversations(customer_id,last_message_at DESC);
CREATE INDEX conversations_business_idx ON conversations(business_id,status,last_message_at DESC);
CREATE TABLE messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES users(id), sender_role text NOT NULL, message_type text NOT NULL DEFAULT 'TEXT',
  body text NOT NULL DEFAULT '', attachment_count integer NOT NULL DEFAULT 0,
  reply_to_message_id uuid REFERENCES messages(id), client_message_id text NOT NULL,
  sequence_number bigint GENERATED ALWAYS AS IDENTITY, sent_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz, deleted_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(conversation_id,client_message_id)
);
CREATE INDEX messages_cursor_idx ON messages(conversation_id,sequence_number DESC);
CREATE TABLE message_attachments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), message_id uuid REFERENCES messages(id) ON DELETE CASCADE,
  conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE, uploader_id uuid NOT NULL REFERENCES users(id),
  storage_key text UNIQUE NOT NULL, file_name text NOT NULL, mime_type text NOT NULL, size_bytes bigint NOT NULL,
  scan_status text NOT NULL DEFAULT 'PENDING', created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE message_read_receipts (
  message_id uuid REFERENCES messages(id) ON DELETE CASCADE, user_id uuid REFERENCES users(id) ON DELETE CASCADE,
  read_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(message_id,user_id)
);
CREATE TABLE internal_conversation_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), conversation_id uuid NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES users(id), body text NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), recipient_user_id uuid NOT NULL REFERENCES users(id),
  recipient_role text NOT NULL, business_id uuid REFERENCES businesses(id), location_id uuid REFERENCES business_locations(id),
  type text NOT NULL, localization_key text NOT NULL, template_variables jsonb NOT NULL DEFAULT '{}',
  title text NOT NULL, body text NOT NULL, data_json jsonb NOT NULL DEFAULT '{}',
  priority text NOT NULL DEFAULT 'NORMAL', deduplication_key text UNIQUE,
  read_at timestamptz, archived_at timestamptz, expires_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notifications_recipient_idx ON notifications(recipient_user_id,created_at DESC) WHERE archived_at IS NULL;
CREATE TABLE notification_deliveries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), notification_id uuid NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
  channel notification_channel NOT NULL, provider text NOT NULL, device_token_id uuid,
  web_push_subscription_id uuid, status text NOT NULL DEFAULT 'PENDING',
  attempt_count integer NOT NULL DEFAULT 0, next_attempt_at timestamptz NOT NULL DEFAULT now(),
  last_attempt_at timestamptz, delivered_at timestamptz, failed_at timestamptz,
  failure_code text, failure_reason text, provider_message_id text,
  UNIQUE(notification_id,channel,device_token_id,web_push_subscription_id)
);
CREATE TABLE device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  platform text NOT NULL CHECK(platform IN ('IOS','ANDROID')), token text NOT NULL UNIQUE,
  app_version text NOT NULL, locale text NOT NULL, device_name text, active boolean NOT NULL DEFAULT true,
  last_seen_at timestamptz NOT NULL DEFAULT now(), created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE web_push_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  endpoint text NOT NULL UNIQUE, p256dh text NOT NULL, auth text NOT NULL, user_agent text,
  active boolean NOT NULL DEFAULT true, last_seen_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE notification_preferences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  notification_type text NOT NULL, in_app_enabled boolean NOT NULL DEFAULT true,
  ios_push_enabled boolean NOT NULL DEFAULT true, android_push_enabled boolean NOT NULL DEFAULT true,
  web_push_enabled boolean NOT NULL DEFAULT true, email_enabled boolean NOT NULL DEFAULT false,
  sms_enabled boolean NOT NULL DEFAULT false, quiet_hours_start time, quiet_hours_end time,
  timezone text NOT NULL DEFAULT 'Asia/Shanghai', created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id,notification_type)
);
CREATE TABLE notification_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), type text NOT NULL, language text NOT NULL,
  title_template text NOT NULL, body_template text NOT NULL, data_schema jsonb NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(type,language)
);
CREATE TABLE notification_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), event_type text NOT NULL, aggregate_type text NOT NULL,
  aggregate_id uuid NOT NULL, actor_id uuid REFERENCES users(id), recipient_id uuid NOT NULL REFERENCES users(id),
  payload_json jsonb NOT NULL, deduplication_key text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(), processed_at timestamptz,
  status text NOT NULL DEFAULT 'PENDING', attempt_count integer NOT NULL DEFAULT 0,
  next_attempt_at timestamptz NOT NULL DEFAULT now(), last_error text
);
CREATE INDEX notification_outbox_idx ON notification_events(status,next_attempt_at);
CREATE TABLE abuse_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), reporter_id uuid NOT NULL REFERENCES users(id),
  conversation_id uuid REFERENCES conversations(id), reported_user_id uuid REFERENCES users(id),
  reason text NOT NULL, details text, status text NOT NULL DEFAULT 'PENDING',
  created_at timestamptz NOT NULL DEFAULT now(), resolved_at timestamptz
);
