/** Light fixtures for platform-admin UI preview (authMode=mock). */

const overview = {
  users: 42,
  businesses: 8,
  memberships: 15,
  pendingInvitations: 2,
  bookings: 128,
  conversations: 34,
  coupons: 19,
  publishedCatalogs: 6,
};

const invitations = [
  {
    id: "inv-preview-1",
    email: "reviewer@preview.local",
    role: "reviewer" as const,
    status: "pending" as const,
    deliveryStatus: "sent" as const,
    createdAt: new Date().toISOString(),
    expiresAt: new Date(Date.now() + 7 * 86400000).toISOString(),
    invitedByEmail: "admin@preview.local",
  },
  {
    id: "inv-preview-2",
    email: "support@preview.local",
    role: "support" as const,
    status: "pending" as const,
    deliveryStatus: "pending" as const,
    createdAt: new Date().toISOString(),
    expiresAt: new Date(Date.now() + 5 * 86400000).toISOString(),
    invitedByEmail: "admin@preview.local",
  },
];

const administrators = [
  {
    sub: "preview-admin-sub",
    email: "admin@preview.local",
    displayName: "Preview Super Admin",
    role: "super_admin" as const,
    status: "active" as const,
    createdAt: new Date().toISOString(),
  },
];

export const mockAdminMe = {
  sub: "preview-admin-sub",
  role: "super_admin",
};

export function mockAdminFetch<T>(path: string, init?: RequestInit): T {
  const method = (init?.method ?? "GET").toUpperCase();
  const normalized = path.split("?")[0];

  if (method === "GET" && normalized === "/platform-admin/me") {
    return mockAdminMe as T;
  }
  if (method === "GET" && normalized === "/platform-admin/overview") {
    return overview as T;
  }
  if (method === "GET" && normalized === "/platform-admin/invitations") {
    return invitations as T;
  }
  if (method === "GET" && normalized === "/platform-admin/administrators") {
    return administrators as T;
  }
  if (method !== "GET") {
    return { ok: true } as T;
  }
  return [] as T;
}
