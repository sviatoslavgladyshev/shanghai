export function formatScanReference(raw: string): string {
  const value = raw.trim();
  if (!value) return "";

  const bookingMatch = value.match(/^ateno:booking:(.+)$/i);
  if (bookingMatch?.[1]) {
    return `Бронирование ${bookingMatch[1]}`;
  }

  if (/^AT-/i.test(value)) {
    return `Бронирование ${value}`;
  }

  const couponClaim = value.match(/^ateno:coupon-claim:[^:]+:(.+)$/i);
  if (couponClaim?.[1]) {
    return `Купон · гость ${couponClaim[1].slice(0, 8)}…`;
  }

  const couponMatch = value.match(/^ateno:coupon(?::|\/)?(.+)$/i);
  if (couponMatch?.[1]) {
    return `Купон ${couponMatch[1]}`;
  }

  if (value.length <= 24) return value;
  return `${value.slice(0, 20)}…`;
}

export function isSupportedScanPayload(raw: string): boolean {
  const value = raw.trim();
  if (value.length < 3) return false;
  if (/^ateno:booking:/i.test(value) || /^AT-/i.test(value)) return true;
  if (/^ateno:coupon/i.test(value)) return true;
  // Allow short opaque coupon/booking codes that desktop already accepts.
  return /^[A-Za-z0-9._:-]{3,64}$/.test(value);
}
