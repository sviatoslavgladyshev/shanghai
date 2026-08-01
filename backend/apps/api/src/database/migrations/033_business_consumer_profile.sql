-- Consumer-facing profile fields shown on the Flutter business detail screen.
ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS russian_speaking boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS english_speaking boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS passport_required boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS chinese_phone_required boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS chinese_id_required boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS reservation_required boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS payment_methods text[] NOT NULL DEFAULT ARRAY['Alipay', 'WeChat Pay']::text[],
  ADD COLUMN IF NOT EXISTS price_range text NOT NULL DEFAULT '¥¥',
  ADD COLUMN IF NOT EXISTS metro text;

COMMENT ON COLUMN businesses.russian_speaking IS 'Shown on consumer detail: staff speak Russian';
COMMENT ON COLUMN businesses.english_speaking IS 'Shown on consumer detail: staff speak English';
COMMENT ON COLUMN businesses.payment_methods IS 'Payment chips on consumer detail';
COMMENT ON COLUMN businesses.price_range IS 'Consumer list/detail price hint e.g. ¥¥';
COMMENT ON COLUMN businesses.metro IS 'Nearest metro label shown on consumer detail';
