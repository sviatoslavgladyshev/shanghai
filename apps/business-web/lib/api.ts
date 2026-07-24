export type ApiEnvelope<T> = { data: T; meta?: Record<string, unknown> };
export type Booking = {
  id: string; confirmation_code: string; status: string; starts_at: string;
  customer_name: string; party_size: number; total_minor: number; currency: string;
};
export type Conversation = {
  id: string; subject?: string; category: string; status: string;
  unread_count: number; last_message_at: string; customer_id: string;
};
export type Message = {
  id: string; body: string; sender_role: string; sent_at: string;
  sequence_number: number; attachments?: Attachment[];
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
  const payload = (await response.json()) as ApiEnvelope<T> & {
    error?: { code?: string; message?: string };
  };
  if (!response.ok) throw new PortalApiError(
    response.status, payload.error?.code ?? "API_ERROR",
    payload.error?.message ?? `HTTP ${response.status}`
  );
  return payload.data;
}

export class PortalApiError extends Error {
  constructor(public status: number, public code: string, message: string) {
    super(message);
  }
}
