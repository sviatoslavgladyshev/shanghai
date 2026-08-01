import {
  BOOKING_ID,
  CATALOG_ID,
  CONVERSATION_ID,
  COUPON_ID,
  OWNER_SUB,
  TEA_HOUSE_ID,
  isoDaysFromNow,
  type MockBooking,
  type MockConversation,
  type MockCoupon,
  type MockInvitation,
  type MockLocation,
  type MockMember,
  type MockNotification,
  type MockScanSession,
  type MockService,
} from "./fixtures";

export const SCAN_SESSION_KEY = "ateno.preview.scanSession";

export function readScanSession(): MockScanSession | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(SCAN_SESSION_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as MockScanSession;
  } catch {
    return null;
  }
}

export function writeScanSession(session: MockScanSession | null) {
  if (typeof window === "undefined") return;
  if (!session) {
    window.localStorage.removeItem(SCAN_SESSION_KEY);
    return;
  }
  window.localStorage.setItem(SCAN_SESSION_KEY, JSON.stringify(session));
}

function createInitialState() {
  const identity = {
    user: {
      sub: OWNER_SUB,
      email: "owner@preview.local",
      displayName: "Preview",
      lastName: "Owner",
    },
    memberships: [
      {
        businessId: TEA_HOUSE_ID,
        businessName: "Чайный дом Юйюань",
        role: "owner" as const,
        status: "active" as const,
        verificationState: "APPROVED" as const,
      },
      {
        businessId: "10000000-0000-4000-8000-000000000002",
        businessName: "Кофейня на Нанкинской",
        role: "manager" as const,
        status: "active" as const,
        verificationState: "PENDING" as const,
      },
    ],
  };

  return {
    identity,
    bookings: [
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
    ] as MockBooking[],
    conversations: [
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
    ] as MockConversation[],
    messages: [
      {
        id: "80000000-0000-4000-8000-000000000001",
        body: "Здравствуйте! Можно прийти на 15 минут раньше?",
        sender_role: "CUSTOMER",
        sent_at: isoDaysFromNow(0, 8),
        sequence_number: 1,
        attachments: [],
      },
    ] as Array<Record<string, unknown>>,
    coupons: [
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
    ] as MockCoupon[],
    notifications: [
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
    ] as MockNotification[],
    catalogs: [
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
    ] as Array<Record<string, unknown>>,
    businessProfile: {
      id: TEA_HOUSE_ID,
      name: "Чайный дом Юйюань",
      nameZh: "豫园云茶馆",
      nameEn: "Yuyuan Cloud Tea House",
      legalName: "Yuyuan Cloud Hospitality Co.",
      category: "Кафе",
      countryRegion: "CN",
      city: "Шанхай",
      district: "Хуанпу",
      address: "Шанхай, Хуанпу, Фанбан Чжун Лу, 265",
      addressZh: "上海市黄浦区方浜中路265号",
      metro: "豫园",
      priceRange: "¥¥",
      contactEmail: "hello@yuyuan.preview.local",
      phone: "+86 21 0000 0000",
      telegramHandle: "yuyuan_tea",
      whatsappNumber: "+8613800138000",
      wechatId: "yuyuan_tea_sh",
      description: "Спокойный чайный дом рядом с садом Юйюань.",
      russianSpeaking: true,
      englishSpeaking: true,
      passportRequired: false,
      chinesePhoneRequired: false,
      chineseIdRequired: false,
      reservationRequired: false,
      paymentMethods: ["Alipay", "WeChat Pay", "Карта"],
      verificationState: "APPROVED",
      timezone: "Asia/Shanghai",
      latitude: 31.2272,
      longitude: 121.4925,
      trialStartedAt: isoDaysFromNow(-1) as string | undefined,
      trialEndsAt: isoDaysFromNow(13) as string | undefined,
      onboardingRequiredCompletedAt: isoDaysFromNow(-1) as string | undefined,
    },
    locations: [
      {
        id: "20000000-0000-4000-8000-000000000001",
        businessId: TEA_HOUSE_ID,
        name: "Юйюань · Главный зал",
        address: "上海市黄浦区方浜中路265号",
        capacity: 40,
        timezone: "Asia/Shanghai",
        slotIntervalMinutes: 30,
        active: true,
        latitude: 31.2275,
        longitude: 121.4925,
        amapPlaceId: "B000A7O5QK",
      },
    ] as MockLocation[],
    locationSchedules: {
      "20000000-0000-4000-8000-000000000001": [
        { weekday: 1, opensAt: "10:00", closesAt: "22:00" },
        { weekday: 2, opensAt: "10:00", closesAt: "22:00" },
        { weekday: 3, opensAt: "10:00", closesAt: "22:00" },
        { weekday: 4, opensAt: "10:00", closesAt: "22:00" },
        { weekday: 5, opensAt: "10:00", closesAt: "22:00" },
        { weekday: 6, opensAt: "11:00", closesAt: "23:00" },
      ],
    } as Record<
      string,
      Array<{ weekday: number; opensAt: string; closesAt: string; capacity?: number }>
    >,
    services: [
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
    ] as MockService[],
    customers: [
      {
        id: "00000000-0000-4000-8000-000000000099",
        display_name: "Demo Traveler",
        email: "traveler@preview.local",
        phone: "+86 138 0000 0099",
        bookings_count: 2,
        lastBookingAt: isoDaysFromNow(0, 7),
      },
    ],
    staff: [
      {
        id: "40000000-0000-4000-8000-000000000010",
        display_name: "Мэй",
        role: "STAFF",
      },
    ],
    members: [
      {
        userSub: identity.user.sub,
        email: identity.user.email,
        displayName: identity.user.displayName,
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
    ] as MockMember[],
    invitations: [
      {
        id: "90000000-0000-4000-8000-000000000001",
        email: "invitee@preview.local",
        role: "staff",
        status: "pending",
        deliveryStatus: "sent",
        invitedBy: identity.user.displayName,
        createdAt: isoDaysFromNow(-2),
        expiresAt: isoDaysFromNow(12),
      },
    ] as MockInvitation[],
  };
}

export type MockState = ReturnType<typeof createInitialState>;

/** Single mutable store — mutate properties in place; never reassign the export. */
export const mockState: MockState = createInitialState();

/** Restore seed fixtures (for tests). */
export function resetMockState() {
  const next = createInitialState();
  for (const key of Object.keys(mockState) as Array<keyof MockState>) {
    (mockState as Record<string, unknown>)[key] = next[key];
  }
}
