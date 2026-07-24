export function calculateCouponDiscount(input: {
  subtotalMinor: number;
  percentage?: number | null;
  fixedMinor?: number | null;
  maximumMinor?: number | null;
}) {
  const raw = input.percentage != null
    ? Math.floor(input.subtotalMinor * input.percentage / 100)
    : input.fixedMinor ?? 0;
  const capped = input.maximumMinor == null ? raw : Math.min(raw, input.maximumMinor);
  return Math.max(0, Math.min(input.subtotalMinor, capped));
}

export function assertBookingTransition(
  current: string,
  next: string,
  actor: "CUSTOMER" | "BUSINESS",
) {
  const allowed = actor === "CUSTOMER"
    ? new Set(["PENDING:CANCELLED_BY_CUSTOMER", "CONFIRMED:CANCELLED_BY_CUSTOMER"])
    : new Set([
        "PENDING:CONFIRMED", "PENDING:REJECTED", "PENDING:CANCELLED_BY_BUSINESS",
        "CONFIRMED:CHECKED_IN", "CONFIRMED:CANCELLED_BY_BUSINESS", "CONFIRMED:NO_SHOW",
        "CHECKED_IN:COMPLETED", "CHECKED_IN:NO_SHOW",
      ]);
  if (!allowed.has(`${current}:${next}`)) {
    throw new Error(`Invalid ${actor.toLowerCase()} transition: ${current} -> ${next}`);
  }
}

export function isInsideQuietHours(
  localMinutes: number,
  startsAt: number | null,
  endsAt: number | null,
) {
  if (startsAt == null || endsAt == null || startsAt === endsAt) return false;
  return startsAt < endsAt
    ? localMinutes >= startsAt && localMinutes < endsAt
    : localMinutes >= startsAt || localMinutes < endsAt;
}
