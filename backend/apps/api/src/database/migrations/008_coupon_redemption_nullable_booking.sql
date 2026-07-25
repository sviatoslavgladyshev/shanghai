-- Allow in-person coupon redemptions that are not tied to a booking.
ALTER TABLE coupon_redemptions
  ALTER COLUMN booking_id DROP NOT NULL;
