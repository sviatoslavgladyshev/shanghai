export const TEA_HOUSE_ID = "10000000-0000-4000-8000-000000000001";
export const BOOKING_ID = "60000000-0000-4000-8000-000000000001";
export const COUPON_ID = "50000000-0000-4000-8000-000000000001";
export const CONVERSATION_ID = "70000000-0000-4000-8000-000000000001";
export const CATALOG_ID = "a1000000-0000-4000-8000-000000000001";
export const OWNER_SUB = "00000000-0000-4000-8000-000000000001";

export function isoDaysFromNow(days: number, hour = 10) {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + days);
  d.setUTCHours(hour, 0, 0, 0);
  return d.toISOString();
}

export type MockCoupon = {
  id: string;
  title: Record<string, string>;
  status: string;
  type: string;
  starts_at: string;
  expires_at: string;
  discount_percentage?: number | null;
  discount_minor?: number | null;
  currency: string;
  code?: string | null;
  total_redemption_limit?: number | null;
};

export type MockScanSession = {
  id: string;
  token: string;
  status: string;
  last_payload: string | null;
  last_scanned_at: string | null;
  expires_at: string;
  business_name?: string;
};

export type MockLocation = {
  id: string;
  businessId: string;
  name: string;
  address: string;
  capacity: number | null;
  timezone: string;
  slotIntervalMinutes: number;
  active: boolean;
  latitude?: number | null;
  longitude?: number | null;
  amapPlaceId?: string | null;
};

export type MockService = {
  id: string;
  businessId: string;
  name: Record<string, string>;
  description: Record<string, string>;
  durationMinutes: number;
  priceMinor: number;
  currency: string;
  active: boolean;
  locationIds: string[];
  maximumParticipants: number;
  bufferBeforeMinutes: number;
  bufferAfterMinutes: number;
};

export type MockMember = {
  userSub: string;
  email: string;
  displayName: string;
  role: string;
  status: string;
  createdAt: string;
};

export type MockInvitation = {
  id: string;
  email: string;
  role: string;
  status: string;
  deliveryStatus?: string;
  invitedBy: string;
  createdAt: string;
  expiresAt: string;
};

export type MockBooking = {
  id: string;
  confirmation_code: string;
  status: string;
  starts_at: string;
  customer_name: string;
  party_size: number;
  total_minor: number;
  currency: string;
};

export type MockConversation = {
  id: string;
  subject: string;
  category: string;
  status: string;
  unread_count: number;
  last_message_at: string;
  customer_id: string;
  kind: "CUSTOMER";
  customer_name: string;
  counterpart_name: string;
  last_message: string;
  peer_online: boolean;
  peer_last_seen_at: string;
  pinned?: boolean;
  pinned_at?: string | null;
  archived?: boolean;
  archived_at?: string | null;
};

export type MockNotification = {
  id: string;
  type: string;
  title: string;
  body: string;
  priority: string;
  created_at: string;
  data_json: Record<string, string>;
  read_at?: string;
};
