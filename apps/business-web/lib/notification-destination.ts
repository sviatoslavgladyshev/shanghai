import type { Notification } from "@/lib/api";

/** Resolve where a notification toast "Открыть" should navigate. */
export function notificationDestination(notification: Notification): string {
  const data = notification.data_json ?? {};
  const type = notification.type.toUpperCase();

  if (type.includes("MESSAGE")) {
    const conversationId = data.conversationId;
    if (typeof conversationId === "string" && conversationId) {
      return `/messages?conversationId=${encodeURIComponent(conversationId)}`;
    }
    return "/messages";
  }

  if (type.includes("BOOKING")) {
    const bookingId = data.bookingId;
    if (typeof bookingId === "string" && bookingId) {
      return `/bookings?bookingId=${encodeURIComponent(bookingId)}`;
    }
    const code = data.confirmationCode ?? data.code;
    if (typeof code === "string" && code) {
      return `/bookings?code=${encodeURIComponent(code)}`;
    }
    return "/bookings";
  }

  if (type.includes("COUPON")) {
    const couponId = data.couponId;
    if (typeof couponId === "string" && couponId) {
      return `/coupons?couponId=${encodeURIComponent(couponId)}`;
    }
    return "/coupons";
  }

  return "/notifications";
}
