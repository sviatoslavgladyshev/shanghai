export type ApiEnvelope<T> = { data: T; meta?: Record<string, unknown> };
export type Booking = {
  id: string; confirmation_code: string; status: string; starts_at: string;
  customer_name: string; party_size: number; total_minor: number; currency: string;
};
export type Conversation = {
  id: string; subject?: string; category: string; status: string;
  unread_count: number; last_message_at: string; customer_id?: string | null;
  kind?: "CUSTOMER" | "B2B";
  counterpart_name?: string;
  counterpart_business_id?: string | null;
  peer_business_id?: string | null;
  last_message?: string | null;
  customer_name?: string | null;
  peer_online?: boolean;
  peer_last_seen_at?: string | null;
  peer_typing?: boolean;
  pinned?: boolean;
  archived?: boolean;
  pinned_at?: string | null;
  archived_at?: string | null;
};
export type DirectoryBusiness = {
  id: string; name: string; category?: string | null; city?: string | null;
  countryRegion?: string | null;
  peerRating?: number; peerReviewCount?: number; peerLikeCount?: number;
  rating?: number; reviewCount?: number; likeCount?: number;
  score?: number; hadB2bConversation?: boolean;
};
export type Message = {
  id: string; body: string; sender_role: string; sent_at: string;
  sequence_number: number; attachments?: Attachment[];
  sender_business_id?: string | null;
  edited_at?: string | null;
  deleted_at?: string | null;
  deleted?: boolean;
  encrypted?: boolean;
  message_type?: string;
};
export type Attachment = {
  id: string; file_name: string; mime_type: string; size_bytes: number;
  download_url?: string;
};
export type Coupon = {
  id: string; title: Record<string, string>; status: string; type: string;
  starts_at: string; expires_at: string; total_redemption_limit?: number;
};
export type Notification = {
  id: string; type: string; title: string; body: string; priority: string;
  read_at?: string; created_at: string; data_json?: Record<string, unknown>;
};
export type BusinessAnalytics = {
  from: string;
  to: string;
  bookings: number;
  completed: number;
  today: number;
  revenueMinor: number;
  currency: string;
  likes: number;
  favorites: number;
  reviews: number;
  avgRating: number;
  messages: number;
  couponsRedeemed: number;
  impressions: number;
  clicks: number;
  converts: number;
  ctr: number;
  series: {
    bookings: Array<{ day: string; bookings: number; revenueMinor: number }>;
    engagement: Array<{
      day: string;
      impressions: number;
      clicks: number;
      converts: number;
    }>;
  };
  funnel: {
    impressions: number;
    clicks: number;
    favoritesOrLikes: number;
    bookings: number;
  };
  insights: Array<{
    id: string;
    severity: string;
    title: string;
    detail: string;
  }>;
};
import { runtimeConfig } from "./runtime-config";
import { authenticatedFetch } from "./authenticated-fetch";
import { mockApiFetch } from "./mock-api";

async function parseApiResponse<T>(response: Response): Promise<T> {
  if (response.status === 204) {
    return undefined as T;
  }
  const payload = (await response.json().catch(() => ({}))) as ApiEnvelope<T> & {
    error?: { code?: string; message?: string };
    code?: string;
    message?: string;
  };
  if (!response.ok) {
    const code = payload.error?.code ?? payload.code ?? "API_ERROR";
    const message =
      payload.error?.message ??
      payload.message ??
      `HTTP ${response.status}`;
    throw new PortalApiError(response.status, code, message);
  }
  return payload.data;
}

function apiUrl(path: string): string {
  const baseUrl = runtimeConfig().apiBaseUrl;
  return `${baseUrl.replace(/\/$/, "")}/api/v1${path}`;
}

/** Authenticated portal API calls. */
export async function apiFetch<T>(
  path: string,
  init?: RequestInit,
): Promise<T> {
  const config = runtimeConfig();
  if (config.authMode === "mock") {
    if (config.environment !== "dev_preview") {
      throw new Error("Mock API is only available in dev_preview");
    }
    return mockApiFetch<T>(path, init, config);
  }
  const headers = new Headers(init?.headers);
  if (init?.body != null && !headers.has("content-type")) {
    headers.set("content-type", "application/json");
  }
  const response = await authenticatedFetch(apiUrl(path), {
    ...init,
    headers,
  });
  return parseApiResponse<T>(response);
}

/**
 * Public API calls that must work before sign-in (e.g. invitation preview).
 * Does not attach a Bearer token.
 */
export async function publicApiFetch<T>(
  path: string,
  init?: RequestInit,
): Promise<T> {
  const config = runtimeConfig();
  if (config.authMode === "mock") {
    if (config.environment !== "dev_preview") {
      throw new Error("Mock API is only available in dev_preview");
    }
    return mockApiFetch<T>(path, init, config);
  }
  const headers = new Headers(init?.headers);
  if (init?.body != null && !headers.has("content-type")) {
    headers.set("content-type", "application/json");
  }
  const response = await fetch(apiUrl(path), { ...init, headers });
  return parseApiResponse<T>(response);
}

export class PortalApiError extends Error {
  constructor(public status: number, public code: string, message: string) {
    super(message);
  }
}
