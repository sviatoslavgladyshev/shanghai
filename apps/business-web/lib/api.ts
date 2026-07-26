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
};
export type DirectoryBusiness = {
  id: string; name: string; category?: string | null; city?: string | null;
  countryRegion?: string | null;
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
import { runtimeConfig } from "./runtime-config";
import { authenticatedFetch } from "./authenticated-fetch";

export async function apiFetch<T>(
  path: string,
  init?: RequestInit,
): Promise<T> {
  const baseUrl = runtimeConfig().apiBaseUrl;
  const response = await authenticatedFetch(`${baseUrl.replace(/\/$/, "")}/api/v1${path}`, {
    ...init,
    headers: {
      "content-type": "application/json",
      ...init?.headers,
    },
  });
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

export class PortalApiError extends Error {
  constructor(public status: number, public code: string, message: string) {
    super(message);
  }
}
