export type BusinessLocation = {
  id: string;
  name: string;
  address?: string | null;
  capacity?: number | null;
  timezone?: string | null;
  slotIntervalMinutes?: number | null;
};

export type BusinessCustomer = {
  id: string;
  name: string;
  email?: string | null;
  phone?: string | null;
  bookingsCount: number;
  lastBookingAt?: string | null;
  lifetimeValueMinor?: number | null;
  currency?: string | null;
};

type RawRecord = Record<string, unknown>;

function asString(value: unknown): string | undefined {
  return typeof value === "string" && value.trim() ? value : undefined;
}

function asNumber(value: unknown): number | undefined {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim() && !Number.isNaN(Number(value))) {
    return Number(value);
  }
  return undefined;
}

export function normalizeLocation(raw: RawRecord): BusinessLocation | null {
  const id = asString(raw.id);
  const name = asString(raw.name);
  if (!id || !name) return null;
  return {
    id,
    name,
    address: asString(raw.address) ?? null,
    capacity: asNumber(raw.capacity) ?? null,
    timezone: asString(raw.timezone) ?? null,
    slotIntervalMinutes:
      asNumber(raw.slotIntervalMinutes) ??
      asNumber(raw.slot_interval_minutes) ??
      null,
  };
}

export function normalizeCustomer(raw: RawRecord): BusinessCustomer | null {
  const id =
    asString(raw.customerSub) ??
    asString(raw.customer_id) ??
    asString(raw.id);
  const name =
    asString(raw.name) ??
    asString(raw.display_name) ??
    asString(raw.displayName);
  if (!id || !name) return null;
  return {
    id,
    name,
    email: asString(raw.email) ?? null,
    phone: asString(raw.phone) ?? null,
    bookingsCount:
      asNumber(raw.bookings) ??
      asNumber(raw.bookings_count) ??
      asNumber(raw.bookingsCount) ??
      0,
    lastBookingAt:
      asString(raw.lastBookingAt) ??
      asString(raw.last_booking_at) ??
      null,
    lifetimeValueMinor:
      asNumber(raw.lifetimeValueMinor) ??
      asNumber(raw.lifetime_value_minor) ??
      null,
    currency: asString(raw.currency) ?? null,
  };
}

export type CustomerActivity =
  | "new"
  | "active"
  | "regular"
  | "inactive";

export function deriveCustomerActivity(
  customer: BusinessCustomer,
): CustomerActivity {
  const count = customer.bookingsCount;
  if (count <= 1) return "new";
  if (count >= 5) return "regular";
  if (customer.lastBookingAt) {
    const days =
      (Date.now() - new Date(customer.lastBookingAt).getTime()) /
      (1000 * 60 * 60 * 24);
    if (days > 90) return "inactive";
  }
  return "active";
}

export function customerActivityLabel(activity: CustomerActivity): string {
  switch (activity) {
    case "new":
      return "Новый";
    case "regular":
      return "Постоянный";
    case "inactive":
      return "Неактивный";
    default:
      return "Активный";
  }
}

export function customerActivityTone(
  activity: CustomerActivity,
): "neutral" | "success" | "warning" | "info" {
  switch (activity) {
    case "new":
      return "info";
    case "regular":
      return "success";
    case "inactive":
      return "warning";
    default:
      return "neutral";
  }
}

export function conversationDisplayName(conversation: {
  counterpart_name?: string | null;
  customer_name?: string | null;
  subject?: string | null;
  category?: string;
  kind?: string;
}): string {
  return (
    conversation.counterpart_name ||
    conversation.customer_name ||
    conversation.subject ||
    (conversation.kind === "B2B" ? "Бизнес-партнёр" : "Клиент")
  );
}
