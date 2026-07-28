import type { RuntimeConfig } from "./runtime-config";

const TEA_HOUSE_ID = "10000000-0000-4000-8000-000000000001";
const BOOKING_ID = "60000000-0000-4000-8000-000000000001";
const COUPON_ID = "50000000-0000-4000-8000-000000000001";
const CONVERSATION_ID = "70000000-0000-4000-8000-000000000001";
const CATALOG_ID = "a1000000-0000-4000-8000-000000000001";

function isoDaysFromNow(days: number, hour = 10) {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + days);
  d.setUTCHours(hour, 0, 0, 0);
  return d.toISOString();
}

const mockIdentity = {
  user: {
    sub: "00000000-0000-4000-8000-000000000001",
    email: "owner@preview.local",
    displayName: "Preview Owner",
  },
  memberships: [
    {
      businessId: TEA_HOUSE_ID,
      businessName: "Чайный дом Юйюань",
      role: "owner" as const,
      status: "active" as const,
    },
    {
      businessId: "10000000-0000-4000-8000-000000000002",
      businessName: "Кофейня на Нанкинской",
      role: "manager" as const,
      status: "active" as const,
    },
  ],
};

let bookings = [
  {
    id: BOOKING_ID,
    confirmation_code: "AT-DEMO001",
    status: "CONFIRMED",
    starts_at: isoDaysFromNow(2),
    customer_name: "Demo Traveler",
    party_size: 2,
    total_minor: 33600,
    currency: "CNY",
  },
  {
    id: "60000000-0000-4000-8000-000000000002",
    confirmation_code: "AT-DEMO002",
    status: "COMPLETED",
    starts_at: isoDaysFromNow(-10),
    customer_name: "Demo Traveler",
    party_size: 3,
    total_minor: 0,
    currency: "CNY",
  },
];

let conversations = [
  {
    id: CONVERSATION_ID,
    subject: "Можно прийти раньше?",
    category: "BOOKING_QUESTION",
    status: "AWAITING_BUSINESS",
    unread_count: 1,
    last_message_at: new Date().toISOString(),
    customer_id: "00000000-0000-4000-8000-000000000099",
    kind: "CUSTOMER" as const,
    customer_name: "Demo Traveler",
    last_message: "Здравствуйте! Можно прийти на 15 минут раньше?",
    peer_online: true,
    peer_last_seen_at: new Date().toISOString(),
  },
];

let messages: Array<Record<string, unknown>> = [
  {
    id: "80000000-0000-4000-8000-000000000001",
    body: "Здравствуйте! Можно прийти на 15 минут раньше?",
    sender_role: "CUSTOMER",
    sent_at: isoDaysFromNow(0, 8),
    sequence_number: 1,
    attachments: [],
  },
];

let coupons = [
  {
    id: COUPON_ID,
    title: { ru: "−20% на чайную церемонию", en: "20% off tea ceremony" },
    status: "ACTIVE",
    type: "PERCENTAGE_DISCOUNT",
    starts_at: isoDaysFromNow(-1),
    expires_at: isoDaysFromNow(30),
    total_redemption_limit: 100,
  },
];

let notifications = [
  {
    id: "90000000-0000-4000-8000-000000000001",
    type: "NEW_BOOKING_RECEIVED",
    title: "Новое бронирование",
    body: "AT-DEMO001 ожидает внимания",
    priority: "NORMAL",
    created_at: isoDaysFromNow(0, 7),
    data_json: { bookingId: BOOKING_ID },
  },
  {
    id: "90000000-0000-4000-8000-000000000002",
    type: "UNREAD_CUSTOMER_MESSAGE",
    title: "Новое сообщение",
    body: "Клиент задал вопрос о бронировании",
    priority: "NORMAL",
    created_at: isoDaysFromNow(0, 8),
    data_json: { conversationId: CONVERSATION_ID },
  },
];

let catalogs: Array<Record<string, unknown>> = [
  {
    id: CATALOG_ID,
    business_id: TEA_HOUSE_ID,
    kind: "MENU",
    title: { ru: "Меню чайного дома", en: "Tea house menu" },
    description: { ru: "Классические чаи и закуски" },
    status: "PUBLISHED",
    photos: [],
    sections: [
      {
        id: "a2000000-0000-4000-8000-000000000001",
        title: { ru: "Чай", en: "Tea" },
        items: [
          {
            id: "a3000000-0000-4000-8000-000000000001",
            title: { ru: "Лунцзин", en: "Longjing" },
            description: { ru: "Зелёный чай" },
            price_minor: 6800,
            currency: "CNY",
            is_available: true,
          },
        ],
      },
    ],
  },
];

const businessProfile = {
  id: TEA_HOUSE_ID,
  legal_name: "Yuyuan Cloud Hospitality Co.",
  public_name: "Чайный дом Юйюань",
  category: "Кафе",
  city: "Шанхай",
  address: "上海市黄浦区方浜中路265号",
  description: "Спокойный чайный дом рядом с садом Юйюань.",
  verification_state: "APPROVED",
  timezone: "Asia/Shanghai",
};

const locations = [
  {
    id: "20000000-0000-4000-8000-000000000001",
    name: "Юйюань · Главный зал",
    address: "上海市黄浦区方浜中路265号",
    capacity: 40,
  },
];

const services = [
  {
    id: "30000000-0000-4000-8000-000000000001",
    name: { ru: "Чайная церемония", en: "Tea ceremony" },
    duration_minutes: 60,
    price_minor: 16800,
    currency: "CNY",
  },
];

const customers = [
  {
    id: "00000000-0000-4000-8000-000000000099",
    display_name: "Demo Traveler",
    email: "traveler@preview.local",
    bookings_count: 2,
  },
];

const staff = [
  {
    id: "40000000-0000-4000-8000-000000000010",
    display_name: "Мэй",
    role: "STAFF",
  },
];

function pathOnly(input: string) {
  try {
    if (input.startsWith("http")) return new URL(input).pathname;
  } catch {
    /* ignore */
  }
  return input;
}

function apiPath(input: string) {
  const pathname = pathOnly(input);
  const marker = "/api/v1";
  const idx = pathname.indexOf(marker);
  return idx >= 0 ? pathname.slice(idx + marker.length) : pathname;
}

function parseBody(init?: RequestInit): Record<string, unknown> {
  if (!init?.body || typeof init.body !== "string") return {};
  try {
    return JSON.parse(init.body) as Record<string, unknown>;
  } catch {
    return {};
  }
}

function queryParams(input: string) {
  try {
    const url = input.startsWith("http")
      ? new URL(input)
      : new URL(input, "https://preview.local");
    return url.searchParams;
  } catch {
    return new URLSearchParams();
  }
}

/** Resolve fixture data for business portal UI preview (authMode=mock). */
export function mockApiFetch<T>(
  pathOrUrl: string,
  init?: RequestInit,
  config?: RuntimeConfig,
): T {
  const method = (init?.method ?? "GET").toUpperCase();
  const path = apiPath(pathOrUrl);
  const params = queryParams(pathOrUrl);
  const body = parseBody(init);
  const businessId = config?.businessId ?? TEA_HOUSE_ID;

  if (method === "GET" && path === "/me") {
    return {
      ...mockIdentity,
      memberships: mockIdentity.memberships.map((m) =>
        m.businessId === TEA_HOUSE_ID ? { ...m, businessId } : m,
      ),
    } as T;
  }

  if (method === "GET" && path === `/businesses/${businessId}`) {
    return { ...businessProfile, id: businessId } as T;
  }
  if (method === "PATCH" && path === `/businesses/${businessId}`) {
    Object.assign(businessProfile, body);
    return { ...businessProfile, id: businessId } as T;
  }

  if (method === "GET" && path === `/businesses/${businessId}/customers`) {
    return customers as T;
  }
  if (method === "GET" && path.startsWith(`/businesses/${businessId}/analytics`)) {
    const to = new Date().toISOString().slice(0, 10);
    const from = new Date(Date.now() - 29 * 86_400_000).toISOString().slice(0, 10);
    return {
      from,
      to,
      bookings: bookings.length,
      completed: 1,
      today: 0,
      revenueMinor: 33600,
      currency: "CNY",
      likes: 12,
      favorites: 4,
      reviews: 3,
      avgRating: 4.6,
      messages: conversations.length,
      couponsRedeemed: 1,
      impressions: 240,
      clicks: 48,
      converts: 9,
      ctr: 0.2,
      series: {
        bookings: [
          { day: from, bookings: 1, revenueMinor: 16800 },
          { day: to, bookings: bookings.length, revenueMinor: 16800 },
        ],
        engagement: [
          { day: from, impressions: 80, clicks: 12, converts: 2 },
          { day: to, impressions: 160, clicks: 36, converts: 7 },
        ],
      },
      funnel: {
        impressions: 240,
        clicks: 48,
        favoritesOrLikes: 16,
        bookings: bookings.length,
      },
      insights: [
        {
          id: "add_coupon",
          severity: "medium",
          title: "Добавьте купон",
          detail: "Активный купон повышает конверсию из каталога в визит.",
        },
        {
          id: "ask_reviews",
          severity: "low",
          title: "Просите отзывы после визита",
          detail: "Несколько свежих отзывов заметно поднимают рейтинг в каталоге.",
        },
      ],
    } as T;
  }
  if (method === "GET" && path === `/businesses/${businessId}/locations`) {
    return locations as T;
  }
  if (method === "GET" && path === `/businesses/${businessId}/services`) {
    return services as T;
  }
  if (method === "GET" && path === `/businesses/${businessId}/staff`) {
    return staff as T;
  }
  if (method === "GET" && path === `/businesses/${businessId}/team`) {
    return [
      {
        userId: mockIdentity.user.sub,
        email: mockIdentity.user.email,
        role: "owner",
        status: "active",
      },
    ] as T;
  }

  if (method === "GET" && path.startsWith("/business/bookings")) {
    const status = params.get("status");
    const rows = status
      ? bookings.filter((b) => b.status === status)
      : bookings;
    return rows as T;
  }
  if (method === "PATCH" && path.match(/^\/business\/bookings\/[^/]+\/status$/)) {
    const id = path.split("/")[3];
    bookings = bookings.map((b) =>
      b.id === id ? { ...b, status: String(body.status ?? b.status) } : b,
    );
    return bookings.find((b) => b.id === id) as T;
  }
  if (
    method === "GET" &&
    (path.match(/^\/business\/bookings\/lookup/) ||
      path.match(/^\/business\/bookings\/by-code\//))
  ) {
    return bookings[0] as T;
  }
  if (method === "POST" && path === "/business/bookings/check-in") {
    return { ...bookings[0], status: "CHECKED_IN" } as T;
  }

  if (method === "GET" && path.startsWith("/business/conversations")) {
    if (path.endsWith("/messages")) {
      return messages as T;
    }
    return conversations as T;
  }
  if (method === "POST" && path === "/business/conversations") {
    const created = {
      id: `70000000-0000-4000-8000-${Date.now()}`,
      subject: String(body.subject ?? "Новый диалог"),
      category: String(body.category ?? "GENERAL"),
      status: "OPEN",
      unread_count: 0,
      last_message_at: new Date().toISOString(),
      customer_id: "00000000-0000-4000-8000-000000000099",
      kind: "CUSTOMER" as const,
      customer_name: "Preview Customer",
      last_message: "",
      peer_online: false,
      peer_last_seen_at: new Date().toISOString(),
    };
    conversations = [created, ...conversations];
    return created as T;
  }
  if (method === "POST" && path.includes("/read")) {
    conversations = conversations.map((c) =>
      path.includes(c.id) ? { ...c, unread_count: 0 } : c,
    );
    return { ok: true } as T;
  }
  if (method === "POST" && path.includes("/messages") && !path.includes("/attachments")) {
    const message = {
      id: `80000000-0000-4000-8000-${Date.now()}`,
      body: String(body.body ?? ""),
      sender_role: "BUSINESS",
      sent_at: new Date().toISOString(),
      sequence_number: messages.length + 1,
      attachments: [],
    };
    messages = [...messages, message];
    return message as T;
  }
  if (method === "PATCH" && path.includes("/messages/")) {
    const id = path.split("/").pop()!;
    messages = messages.map((m) =>
      m.id === id ? { ...m, body: body.body ?? m.body, edited_at: new Date().toISOString() } : m,
    );
    return { ok: true } as T;
  }
  if (method === "DELETE" && path.includes("/messages/")) {
    const id = path.split("/").pop()!;
    messages = messages.filter((m) => m.id !== id);
    return { ok: true } as T;
  }
  if (method === "POST" && path.includes("/attachments/presign")) {
    return {
      attachmentId: "att-preview-1",
      uploadUrl: "https://example.invalid/upload",
    } as T;
  }
  if (method === "GET" && path.startsWith("/business/directory")) {
    const peers = [
      {
        id: "10000000-0000-4000-8000-000000000002",
        name: "Aurora Wellness",
        category: "Клиники",
        city: "Шанхай",
        peerRating: 4.5,
        peerReviewCount: 2,
        peerLikeCount: 5,
        rating: 4.6,
        reviewCount: 12,
        likeCount: 30,
        score: 16.2,
        hadB2bConversation: true,
      },
      {
        id: "10000000-0000-4000-8000-000000000003",
        name: "Sea Breeze Café",
        category: "Кафе",
        city: "Шэньчжэнь",
        peerRating: 0,
        peerReviewCount: 0,
        peerLikeCount: 0,
        rating: 4.5,
        reviewCount: 8,
        likeCount: 4,
        score: 7.4,
        hadB2bConversation: false,
      },
    ].sort((a, b) => b.score - a.score);
    return peers as T;
  }

  if (method === "GET" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return {
      liked: false,
      peerLikeCount: 5,
      peerRating: 4.5,
      peerReviewCount: 2,
    } as T;
  }
  if (method === "PUT" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return { ok: true } as T;
  }
  if (method === "DELETE" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return { ok: true } as T;
  }
  if (method === "GET" && path.match(/^\/business\/peers\/[^/]+\/reviews$/)) {
    return {
      reviews: [
        {
          id: "peer-rev-1",
          rating: 5,
          body: "Надёжный партнёр по поставкам.",
          reviewer_business_name: "Чайный дом Юйюань",
          display_name: "Preview Owner",
          created_at: new Date().toISOString(),
        },
      ],
      mine: null,
    } as T;
  }
  if (method === "POST" && path.match(/^\/business\/peers\/[^/]+\/reviews$/)) {
    return {
      id: `peer-rev-${Date.now()}`,
      rating: body.rating ?? 5,
      body: body.body ?? null,
    } as T;
  }

  if (method === "GET" && path.startsWith("/business/coupons")) {
    if (path.includes("/lookup") || path.includes("/by-code/")) {
      return { ...coupons[0], canRedeem: true, code: "AT-COUPON1" } as T;
    }
    return coupons as T;
  }
  if (method === "POST" && path.match(/^\/business\/coupons\/[^/]+\/(pause|resume|archive)$/)) {
    return coupons[0] as T;
  }
  if (method === "POST" && path === "/business/coupons/redeem") {
    return { ok: true, coupon: coupons[0] } as T;
  }

  if (method === "GET" && path.startsWith("/business/notifications/unread-count")) {
    const count = notifications.filter((n) => !("read_at" in n && n.read_at)).length;
    return { count } as T;
  }
  if (method === "GET" && path.startsWith("/business/notifications")) {
    const unreadOnly = params.get("unread") === "true";
    const rows = unreadOnly
      ? notifications.filter((n) => !("read_at" in n && n.read_at))
      : notifications;
    return rows as T;
  }
  if (method === "POST" && path.match(/^\/notifications\/[^/]+\/read$/)) {
    const id = path.split("/")[2];
    notifications = notifications.map((n) =>
      n.id === id ? { ...n, read_at: new Date().toISOString() } : n,
    );
    return { ok: true } as T;
  }

  if (method === "GET" && path === "/business/catalog-capabilities") {
    return {
      aiEnabled: false,
      modes: ["manual"],
      kinds: ["MENU", "PRODUCTS", "TREATMENTS", "SERVICES_LIST", "CUSTOM"],
    } as T;
  }
  if (method === "GET" && path.startsWith("/business/catalogs")) {
    return catalogs as T;
  }
  if (method === "POST" && path === "/business/catalogs") {
    const created = {
      id: `a1000000-0000-4000-8000-${Date.now()}`,
      business_id: businessId,
      kind: "MENU",
      title: (body.title as Record<string, string>) ?? { ru: "Новый каталог", en: "New catalog" },
      description: { ru: "" },
      status: "DRAFT",
      photos: [],
      sections: [],
    };
    catalogs = [created, ...catalogs];
    return created as T;
  }
  if (method === "PATCH" && path.startsWith("/business/catalogs/")) {
    return catalogs[0] as T;
  }
  if (method === "POST" && path.includes("/sections")) {
    return { id: `section-${Date.now()}`, title: body.title ?? { ru: "Секция" }, items: [] } as T;
  }
  if (method === "POST" && path.includes("/items")) {
    return {
      id: `item-${Date.now()}`,
      title: body.title ?? { ru: "Позиция" },
      price_minor: body.price_minor ?? 0,
      currency: "CNY",
    } as T;
  }
  if (method === "POST" && path.includes("/publish")) {
    return { summary: { sections: 1, items: 1 } } as T;
  }
  if (method === "POST" && path === "/uploads") {
    return { key: "preview-upload", url: "https://example.invalid/upload" } as T;
  }
  if (method === "POST" && path === "/uploads/complete") {
    return { id: "upload-preview-1" } as T;
  }

  if (method === "POST" && path === "/business/scan-sessions") {
    return {
      id: "scan-session-1",
      token: "preview-scan-token",
      status: "OPEN",
      expires_at: isoDaysFromNow(1),
    } as T;
  }
  if (method === "GET" && path.startsWith("/business/scan-sessions/")) {
    return {
      id: "scan-session-1",
      token: "preview-scan-token",
      status: "OPEN",
      last_payload: "ateno:booking:AT-DEMO001",
      last_scanned_at: new Date().toISOString(),
      expires_at: isoDaysFromNow(1),
    } as T;
  }

  if (method === "POST" && path === "/presence/heartbeat") {
    return { ok: true } as T;
  }
  if (method === "POST" && path === "/web-push/subscribe") {
    return { ok: true } as T;
  }

  if (method === "GET" && path.startsWith("/business-invitations/preview")) {
    return {
      businessName: "Чайный дом Юйюань",
      email: "invitee@preview.local",
      role: "staff",
    } as T;
  }
  if (method === "POST" && path === "/business-invitations/accept") {
    return { businessId } as T;
  }
  if (method === "POST" && path === "/businesses") {
    return { business: { id: businessId } } as T;
  }

  // Default empty success for unhandled UI mutations.
  if (method !== "GET") {
    return { ok: true } as T;
  }
  return [] as T;
}

export const MOCK_ACCESS_TOKEN = "preview-mock-access-token";
export const MOCK_ID_TOKEN_PAYLOAD = {
  sub: mockIdentity.user.sub,
  email: mockIdentity.user.email,
  "cognito:username": "preview-owner",
};
