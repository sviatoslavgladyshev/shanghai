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
    counterpart_name: "Demo Traveler",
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

type MockCoupon = {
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

let coupons: MockCoupon[] = [
  {
    id: COUPON_ID,
    title: { ru: "−20% на чайную церемонию", en: "20% off tea ceremony" },
    status: "ACTIVE",
    type: "PERCENTAGE_DISCOUNT",
    starts_at: isoDaysFromNow(-1),
    expires_at: isoDaysFromNow(30),
    discount_percentage: 20,
    currency: "CNY",
    code: "TEA20",
    total_redemption_limit: 100,
  },
];

type MockScanSession = {
  id: string;
  token: string;
  status: string;
  last_payload: string | null;
  last_scanned_at: string | null;
  expires_at: string;
  business_name?: string;
};

const SCAN_SESSION_KEY = "ateno.preview.scanSession";

function readScanSession(): MockScanSession | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(SCAN_SESSION_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as MockScanSession;
  } catch {
    return null;
  }
}

function writeScanSession(session: MockScanSession | null) {
  if (typeof window === "undefined") return;
  if (!session) {
    window.localStorage.removeItem(SCAN_SESSION_KEY);
    return;
  }
  window.localStorage.setItem(SCAN_SESSION_KEY, JSON.stringify(session));
}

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
  name: "Чайный дом Юйюань",
  legalName: "Yuyuan Cloud Hospitality Co.",
  category: "Кафе",
  countryRegion: "CN",
  city: "Шанхай",
  address: "上海市黄浦区方浜中路265号",
  contactEmail: "hello@yuyuan.preview.local",
  phone: "+86 21 0000 0000",
  description: "Спокойный чайный дом рядом с садом Юйюань.",
  verificationState: "APPROVED",
  timezone: "Asia/Shanghai",
  trialStartedAt: isoDaysFromNow(-1),
  trialEndsAt: isoDaysFromNow(13),
  onboardingRequiredCompletedAt: isoDaysFromNow(-1),
};

type MockLocation = {
  id: string;
  businessId: string;
  name: string;
  address: string;
  capacity: number | null;
  timezone: string;
  slotIntervalMinutes: number;
  active: boolean;
};

type MockService = {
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

let locations: MockLocation[] = [
  {
    id: "20000000-0000-4000-8000-000000000001",
    businessId: TEA_HOUSE_ID,
    name: "Юйюань · Главный зал",
    address: "上海市黄浦区方浜中路265号",
    capacity: 40,
    timezone: "Asia/Shanghai",
    slotIntervalMinutes: 30,
    active: true,
  },
];

let locationSchedules: Record<
  string,
  Array<{ weekday: number; opensAt: string; closesAt: string; capacity?: number }>
> = {
  "20000000-0000-4000-8000-000000000001": [
    { weekday: 1, opensAt: "10:00", closesAt: "22:00" },
    { weekday: 2, opensAt: "10:00", closesAt: "22:00" },
    { weekday: 3, opensAt: "10:00", closesAt: "22:00" },
    { weekday: 4, opensAt: "10:00", closesAt: "22:00" },
    { weekday: 5, opensAt: "10:00", closesAt: "22:00" },
    { weekday: 6, opensAt: "11:00", closesAt: "23:00" },
  ],
};

let services: MockService[] = [
  {
    id: "30000000-0000-4000-8000-000000000001",
    businessId: TEA_HOUSE_ID,
    name: { ru: "Чайная церемония", en: "Tea ceremony" },
    description: { ru: "Классическая чайная церемония" },
    durationMinutes: 60,
    priceMinor: 16800,
    currency: "CNY",
    active: true,
    locationIds: ["20000000-0000-4000-8000-000000000001"],
    maximumParticipants: 4,
    bufferBeforeMinutes: 0,
    bufferAfterMinutes: 15,
  },
];

const customers = [
  {
    id: "00000000-0000-4000-8000-000000000099",
    display_name: "Demo Traveler",
    email: "traveler@preview.local",
    phone: "+86 138 0000 0099",
    bookings_count: 2,
    lastBookingAt: isoDaysFromNow(0, 7),
  },
];

const staff = [
  {
    id: "40000000-0000-4000-8000-000000000010",
    display_name: "Мэй",
    role: "STAFF",
  },
];

type MockMember = {
  userSub: string;
  email: string;
  displayName: string;
  role: string;
  status: string;
  createdAt: string;
};

type MockInvitation = {
  id: string;
  email: string;
  role: string;
  status: string;
  deliveryStatus?: string;
  invitedBy: string;
  createdAt: string;
  expiresAt: string;
};

let members: MockMember[] = [
  {
    userSub: mockIdentity.user.sub,
    email: mockIdentity.user.email,
    displayName: mockIdentity.user.displayName,
    role: "owner",
    status: "active",
    createdAt: isoDaysFromNow(-120),
  },
  {
    userSub: "00000000-0000-4000-8000-000000000010",
    email: "mei@preview.local",
    displayName: "Мэй",
    role: "staff",
    status: "active",
    createdAt: isoDaysFromNow(-40),
  },
  {
    userSub: "00000000-0000-4000-8000-000000000011",
    email: "li@preview.local",
    displayName: "Ли Вэй",
    role: "manager",
    status: "inactive",
    createdAt: isoDaysFromNow(-20),
  },
];

let invitations: MockInvitation[] = [
  {
    id: "90000000-0000-4000-8000-000000000001",
    email: "invitee@preview.local",
    role: "staff",
    status: "pending",
    deliveryStatus: "sent",
    invitedBy: mockIdentity.user.displayName,
    createdAt: isoDaysFromNow(-2),
    expiresAt: isoDaysFromNow(12),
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
  if (method === "PATCH" && path === "/me") {
    if (typeof body.displayName === "string" && body.displayName.trim()) {
      mockIdentity.user.displayName = body.displayName.trim();
      members = members.map((member) =>
        member.userSub === mockIdentity.user.sub
          ? { ...member, displayName: mockIdentity.user.displayName }
          : member,
      );
    }
    return {
      id: mockIdentity.user.sub,
      email: mockIdentity.user.email,
      displayName: mockIdentity.user.displayName,
    } as T;
  }

  if (method === "GET" && path === `/businesses/${businessId}`) {
    return { ...businessProfile, id: businessId, role: "owner" } as T;
  }
  if (method === "PATCH" && path === `/businesses/${businessId}`) {
    Object.assign(businessProfile, body);
    return { ...businessProfile, id: businessId } as T;
  }

  if (method === "GET" && path === `/businesses/${businessId}/members`) {
    return members as T;
  }
  if (method === "PATCH" && path.match(new RegExp(`^/businesses/${businessId}/members/[^/]+$`))) {
    const userSub = path.split("/").pop()!;
    members = members.map((member) => {
      if (member.userSub !== userSub) return member;
      return {
        ...member,
        role: typeof body.role === "string" ? body.role : member.role,
        status: typeof body.status === "string" ? body.status : member.status,
      };
    });
    const updated = members.find((member) => member.userSub === userSub);
    return (updated ?? { userSub, role: body.role, status: body.status }) as T;
  }
  if (method === "DELETE" && path.match(new RegExp(`^/businesses/${businessId}/members/[^/]+$`))) {
    const userSub = path.split("/").pop()!;
    members = members.filter((member) => member.userSub !== userSub);
    return { ok: true } as T;
  }

  if (method === "GET" && path === `/businesses/${businessId}/invitations`) {
    return invitations as T;
  }
  if (method === "POST" && path === `/businesses/${businessId}/invitations`) {
    const created: MockInvitation = {
      id: `90000000-0000-4000-8000-${String(Date.now()).slice(-12)}`,
      email: String(body.email ?? "").trim().toLowerCase(),
      role: String(body.role ?? "staff"),
      status: "pending",
      deliveryStatus: "sent",
      invitedBy: mockIdentity.user.displayName,
      createdAt: new Date().toISOString(),
      expiresAt: isoDaysFromNow(14),
    };
    invitations = [created, ...invitations];
    return { invitation: created, deliveryStatus: "sent" } as T;
  }
  if (
    method === "POST" &&
    path.match(new RegExp(`^/businesses/${businessId}/invitations/[^/]+/resend$`))
  ) {
    const invitationId = path.split("/")[4];
    invitations = invitations.map((row) =>
      row.id === invitationId
        ? { ...row, deliveryStatus: "sent", createdAt: row.createdAt }
        : row,
    );
    return { id: invitationId, status: "pending", deliveryStatus: "sent" } as T;
  }
  if (
    method === "POST" &&
    path.match(new RegExp(`^/businesses/${businessId}/invitations/[^/]+/revoke$`))
  ) {
    const invitationId = path.split("/")[4];
    invitations = invitations.map((row) =>
      row.id === invitationId ? { ...row, status: "revoked" } : row,
    );
    return { id: invitationId, status: "revoked" } as T;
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
  if (
    method === "GET" &&
    path.startsWith(`/businesses/${businessId}/catalogs`)
  ) {
    return catalogs.filter(
      (c) =>
        c.business_id === businessId ||
        c.business_id === TEA_HOUSE_ID ||
        !c.business_id,
    ) as T;
  }

  // ─── Inventory: services ────────────────────────────────────────────────
  if (method === "GET" && path === "/business/services") {
    const includeInactive = params.get("includeInactive") === "true";
    return (includeInactive
      ? services
      : services.filter((s) => s.active)) as T;
  }
  if (method === "POST" && path === "/business/services") {
    const created = {
      id: `30000000-0000-4000-8000-${Date.now()}`,
      businessId,
      name:
        typeof body.name === "string"
          ? { ru: body.name, en: body.name }
          : (body.name as Record<string, string>) ?? { ru: "Услуга" },
      description:
        typeof body.description === "string"
          ? { ru: body.description }
          : (body.description as Record<string, string>) ?? {},
      durationMinutes: Number(body.durationMinutes ?? 60),
      priceMinor: Number(body.priceMinor ?? 0),
      currency: String(body.currency ?? "CNY"),
      active: body.active !== false,
      locationIds: Array.isArray(body.locationIds)
        ? (body.locationIds as string[])
        : [],
      maximumParticipants: Number(body.maximumParticipants ?? 1),
      bufferBeforeMinutes: Number(body.bufferBeforeMinutes ?? 0),
      bufferAfterMinutes: Number(body.bufferAfterMinutes ?? 0),
    };
    services = [created, ...services];
    return created as T;
  }
  if (method === "PATCH" && path.match(/^\/business\/services\/[^/]+$/)) {
    const id = path.split("/")[3];
    services = services.map((s) => {
      if (s.id !== id) return s;
      return {
        ...s,
        name:
          body.name === undefined
            ? s.name
            : typeof body.name === "string"
              ? { ru: body.name, en: body.name }
              : (body.name as Record<string, string>),
        description:
          body.description === undefined
            ? s.description
            : typeof body.description === "string"
              ? { ru: body.description }
              : (body.description as Record<string, string>),
        durationMinutes:
          body.durationMinutes !== undefined
            ? Number(body.durationMinutes)
            : s.durationMinutes,
        priceMinor:
          body.priceMinor !== undefined
            ? Number(body.priceMinor)
            : s.priceMinor,
        currency:
          body.currency !== undefined ? String(body.currency) : s.currency,
        active: body.active !== undefined ? Boolean(body.active) : s.active,
        locationIds: Array.isArray(body.locationIds)
          ? (body.locationIds as string[])
          : s.locationIds,
        maximumParticipants:
          body.maximumParticipants !== undefined
            ? Number(body.maximumParticipants)
            : s.maximumParticipants,
        bufferBeforeMinutes:
          body.bufferBeforeMinutes !== undefined
            ? Number(body.bufferBeforeMinutes)
            : s.bufferBeforeMinutes,
        bufferAfterMinutes:
          body.bufferAfterMinutes !== undefined
            ? Number(body.bufferAfterMinutes)
            : s.bufferAfterMinutes,
      };
    });
    return services.find((s) => s.id === id) as T;
  }
  if (method === "POST" && path.match(/^\/business\/services\/[^/]+\/archive$/)) {
    const id = path.split("/")[3];
    services = services.map((s) =>
      s.id === id ? { ...s, active: false } : s,
    );
    return services.find((s) => s.id === id) as T;
  }

  // ─── Inventory: locations ───────────────────────────────────────────────
  if (method === "GET" && path === "/business/locations") {
    const includeInactive = params.get("includeInactive") === "true";
    return (includeInactive
      ? locations
      : locations.filter((l) => l.active)) as T;
  }
  if (method === "POST" && path === "/business/locations") {
    const created = {
      id: `20000000-0000-4000-8000-${Date.now()}`,
      businessId,
      name: String(body.name ?? "Локация"),
      address: String(body.address ?? ""),
      timezone: String(body.timezone ?? "Asia/Shanghai"),
      capacity:
        body.capacity !== undefined ? Number(body.capacity) : null,
      slotIntervalMinutes: Number(body.slotIntervalMinutes ?? 30),
      active: body.active !== false,
    };
    locations = [created, ...locations];
    locationSchedules[created.id] = [
      { weekday: 1, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 2, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 3, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 4, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 5, opensAt: "10:00", closesAt: "22:00" },
    ];
    return created as T;
  }
  if (method === "PATCH" && path.match(/^\/business\/locations\/[^/]+$/)) {
    const id = path.split("/")[3];
    locations = locations.map((l) => {
      if (l.id !== id) return l;
      return {
        ...l,
        name: body.name !== undefined ? String(body.name) : l.name,
        address:
          body.address !== undefined ? String(body.address) : l.address,
        timezone:
          body.timezone !== undefined ? String(body.timezone) : l.timezone,
        capacity:
          body.capacity !== undefined
            ? Number(body.capacity)
            : l.capacity,
        slotIntervalMinutes:
          body.slotIntervalMinutes !== undefined
            ? Number(body.slotIntervalMinutes)
            : l.slotIntervalMinutes,
        active: body.active !== undefined ? Boolean(body.active) : l.active,
      };
    });
    return locations.find((l) => l.id === id) as T;
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/locations\/[^/]+\/archive$/)
  ) {
    const id = path.split("/")[3];
    locations = locations.map((l) =>
      l.id === id ? { ...l, active: false } : l,
    );
    return locations.find((l) => l.id === id) as T;
  }
  if (
    method === "GET" &&
    path.match(/^\/business\/locations\/[^/]+\/schedules$/)
  ) {
    const id = path.split("/")[3];
    return (locationSchedules[id] ?? []) as T;
  }
  if (
    method === "PUT" &&
    path.match(/^\/business\/locations\/[^/]+\/schedules$/)
  ) {
    const id = path.split("/")[3];
    const days = Array.isArray(body.days) ? body.days : [];
    locationSchedules[id] = days
      .filter(
        (day) =>
          day &&
          typeof day === "object" &&
          !(day as { closed?: boolean }).closed &&
          (day as { opensAt?: string }).opensAt &&
          (day as { closesAt?: string }).closesAt,
      )
      .map((day) => {
        const row = day as {
          weekday: number;
          opensAt: string;
          closesAt: string;
          capacity?: number;
        };
        return {
          weekday: Number(row.weekday),
          opensAt: String(row.opensAt).slice(0, 5),
          closesAt: String(row.closesAt).slice(0, 5),
          capacity: row.capacity,
        };
      });
    return locationSchedules[id] as T;
  }

  if (
    method === "GET" &&
    (path.match(/^\/business\/bookings\/lookup/) ||
      path.match(/^\/business\/bookings\/by-code\//))
  ) {
    return bookings[0] as T;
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
  if (method === "POST" && path === "/business/bookings/check-in") {
    bookings = bookings.map((b, index) =>
      index === 0 ? { ...b, status: "CHECKED_IN" } : b,
    );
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
      counterpart_name: "Preview Customer",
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
  if (method === "POST" && path === "/business/coupons") {
    const created: MockCoupon = {
      id: `50000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Новый купон" },
      status: "DRAFT",
      type: String(body.type ?? "PERCENTAGE_DISCOUNT"),
      starts_at: String(body.startsAt ?? isoDaysFromNow(0)),
      expires_at: String(body.expiresAt ?? isoDaysFromNow(30)),
      discount_percentage:
        body.discountPercentage !== undefined
          ? Number(body.discountPercentage)
          : null,
      discount_minor:
        body.discountMinor !== undefined ? Number(body.discountMinor) : null,
      currency: String(body.currency ?? "CNY"),
      code: body.code ? String(body.code) : null,
      total_redemption_limit: body.totalRedemptionLimit
        ? Number(body.totalRedemptionLimit)
        : null,
    };
    coupons = [created, ...coupons];
    return created as T;
  }
  if (method === "PATCH" && path.match(/^\/business\/coupons\/[^/]+$/)) {
    const id = path.split("/")[3];
    coupons = coupons.map((c) => {
      if (c.id !== id) return c;
      return {
        ...c,
        title: (body.title as Record<string, string>) ?? c.title,
        type: body.type !== undefined ? String(body.type) : c.type,
        status: body.status !== undefined ? String(body.status) : c.status,
        starts_at:
          body.startsAt !== undefined ? String(body.startsAt) : c.starts_at,
        expires_at:
          body.expiresAt !== undefined ? String(body.expiresAt) : c.expires_at,
        discount_percentage:
          body.discountPercentage !== undefined
            ? (body.discountPercentage as number | null)
            : c.discount_percentage,
        discount_minor:
          body.discountMinor !== undefined
            ? (body.discountMinor as number | null)
            : c.discount_minor,
        currency:
          body.currency !== undefined ? String(body.currency) : c.currency,
        code: body.code !== undefined ? String(body.code) : c.code,
        total_redemption_limit:
          body.totalRedemptionLimit !== undefined
            ? Number(body.totalRedemptionLimit)
            : c.total_redemption_limit,
      };
    });
    return coupons.find((c) => c.id === id) as T;
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/coupons\/[^/]+\/(activate|pause|archive|resume)$/)
  ) {
    const parts = path.split("/");
    const id = parts[3];
    const actionName = parts[4];
    const nextStatus =
      actionName === "activate"
        ? "ACTIVE"
        : actionName === "pause"
          ? "PAUSED"
          : actionName === "archive"
            ? "DISABLED"
            : "ACTIVE";
    coupons = coupons.map((c) =>
      c.id === id ? { ...c, status: nextStatus } : c,
    );
    return coupons.find((c) => c.id === id) as T;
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
  if (method === "POST" && path === "/notifications/read-all") {
    const now = new Date().toISOString();
    notifications = notifications.map((n) =>
      "read_at" in n && n.read_at ? n : { ...n, read_at: now },
    );
    return { data: { read: true } } as T;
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
      kind: String(body.kind ?? "MENU"),
      title: (body.title as Record<string, string>) ?? {
        ru: "Новый каталог",
        en: "New catalog",
      },
      description: { ru: "" },
      status: "DRAFT",
      photos: [],
      sections: [],
    };
    catalogs = [created, ...catalogs];
    return created as T;
  }
  if (method === "PATCH" && path.match(/^\/business\/catalogs\/[^/]+$/)) {
    const id = path.split("/")[3];
    catalogs = catalogs.map((c) =>
      c.id === id
        ? {
            ...c,
            status: body.status !== undefined ? String(body.status) : c.status,
            title: (body.title as Record<string, string>) ?? c.title,
          }
        : c,
    );
    return catalogs.find((c) => c.id === id) as T;
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/catalogs\/[^/]+\/sections$/)
  ) {
    const catalogId = path.split("/")[3];
    const section = {
      id: `a2000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Секция" },
      items: [] as Array<Record<string, unknown>>,
    };
    catalogs = catalogs.map((c) => {
      if (c.id !== catalogId) return c;
      const sections = Array.isArray(c.sections) ? c.sections : [];
      return { ...c, sections: [...sections, section] };
    });
    return section as T;
  }
  if (
    method === "DELETE" &&
    path.match(/^\/business\/catalog-sections\/[^/]+$/)
  ) {
    const sectionId = path.split("/")[3];
    catalogs = catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).filter(
            (s) => s.id !== sectionId,
          )
        : [],
    }));
    return { id: sectionId, deleted: true } as T;
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/catalog-sections\/[^/]+\/items$/)
  ) {
    const sectionId = path.split("/")[3];
    const item = {
      id: `a3000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Позиция" },
      price_minor:
        body.priceMinor !== undefined
          ? body.priceMinor
          : (body.price_minor ?? 0),
      currency: String(body.currency ?? "CNY"),
      is_available: true,
    };
    catalogs = catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).map((s) => {
            if (s.id !== sectionId) return s;
            const items = Array.isArray(s.items) ? s.items : [];
            return { ...s, items: [...items, item] };
          })
        : [],
    }));
    return item as T;
  }
  if (method === "DELETE" && path.match(/^\/business\/catalog-items\/[^/]+$/)) {
    const itemId = path.split("/")[3];
    catalogs = catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).map((s) => ({
            ...s,
            items: Array.isArray(s.items)
              ? (s.items as Array<Record<string, unknown>>).filter(
                  (item) => item.id !== itemId,
                )
              : [],
          }))
        : [],
    }));
    return { id: itemId, deleted: true } as T;
  }
  if (method === "POST" && path.includes("/analyze")) {
    return { summary: { sections: 1, items: 1 } } as T;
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
    const session: MockScanSession = {
      id: `scan-session-${Date.now()}`,
      token: `preview-scan-token-${Date.now()}`,
      status: "OPEN",
      last_payload: null,
      last_scanned_at: null,
      expires_at: isoDaysFromNow(1),
      business_name: "Чайный дом Юйюань",
    };
    writeScanSession(session);
    return { ...session } as T;
  }
  if (method === "GET" && path.startsWith("/business/scan-sessions/")) {
    const session = readScanSession();
    if (!session) {
      throw new Error("Scan session not found");
    }
    return { ...session } as T;
  }
  if (method === "GET" && path.match(/^\/scan-sessions\/[^/]+$/)) {
    const token = decodeURIComponent(path.split("/")[2] ?? "");
    let session = readScanSession();
    // UI preview: allow opening the companion screen with a stable token.
    if (
      (!session || session.token !== token) &&
      (token === "preview-phone" || token.startsWith("preview-scan-token-"))
    ) {
      session = {
        id: "scan-session-preview",
        token,
        status: "OPEN",
        last_payload: null,
        last_scanned_at: null,
        expires_at: isoDaysFromNow(1),
        business_name: "Чайный дом Юйюань",
      };
      writeScanSession(session);
    }
    if (!session || session.token !== token) {
      throw new Error("Ссылка недействительна или истекла. Создайте новую на компьютере.");
    }
    return { ...session } as T;
  }
  if (method === "POST" && path.match(/^\/scan-sessions\/[^/]+\/payload$/)) {
    const token = decodeURIComponent(path.split("/")[2] ?? "");
    const session = readScanSession();
    if (!session || session.token !== token) {
      throw new Error("Ссылка недействительна или истекла. Создайте новую на компьютере.");
    }
    if (session.status !== "OPEN") {
      throw new Error("Сессия закрыта. Создайте новую ссылку на компьютере.");
    }
    const payload = String(body.payload ?? "").trim();
    if (!payload) {
      throw new Error("Пустой код");
    }
    const next: MockScanSession = {
      ...session,
      last_payload: payload,
      last_scanned_at: new Date().toISOString(),
    };
    writeScanSession(next);
    return { ok: true, session: { ...next } } as T;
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
  if (method === "POST" && path === `/businesses/${businessId}/trial/start`) {
    if (!businessProfile.trialStartedAt) {
      businessProfile.trialStartedAt = new Date().toISOString();
      businessProfile.trialEndsAt = isoDaysFromNow(14);
      businessProfile.onboardingRequiredCompletedAt = businessProfile.trialStartedAt;
      return {
        started: true,
        trialStartedAt: businessProfile.trialStartedAt,
        trialEndsAt: businessProfile.trialEndsAt,
        onboardingRequiredCompletedAt: businessProfile.onboardingRequiredCompletedAt,
      } as T;
    }
    return {
      started: false,
      trialStartedAt: businessProfile.trialStartedAt,
      trialEndsAt: businessProfile.trialEndsAt,
      onboardingRequiredCompletedAt: businessProfile.onboardingRequiredCompletedAt,
    } as T;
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
