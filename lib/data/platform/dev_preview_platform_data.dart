/// Static JSON-shaped fixtures for Flutter UI preview (no network).
library;

const String kPreviewBookingId = '60000000-0000-4000-8000-000000000001';
const String kPreviewCouponId = '50000000-0000-4000-8000-000000000001';
const String kPreviewConversationId = '70000000-0000-4000-8000-000000000001';
const String kPreviewBusinessId = '10000000-0000-4000-8000-000000000001';

DateTime get _soon =>
    DateTime.now().toUtc().add(const Duration(days: 2, hours: 10));
DateTime get _couponExpiry =>
    DateTime.now().toUtc().add(const Duration(days: 30));

Map<String, dynamic> previewBookingDetail({
  String id = kPreviewBookingId,
  String status = 'CONFIRMED',
}) {
  final starts = _soon;
  final created = DateTime.now().toUtc().subtract(const Duration(hours: 6));
  return {
    'id': id,
    'status': status,
    'confirmation_code': 'AT-DEMO001',
    'timezone': 'Asia/Shanghai',
    'starts_at': starts.toIso8601String(),
    'ends_at': starts.add(const Duration(hours: 1)).toIso8601String(),
    'created_at': created.toIso8601String(),
    'party_size': 2,
    'total_minor': '33600',
    'discount_minor': '0',
    'subtotal_minor': '33600',
    'currency': 'CNY',
    'business_id': kPreviewBusinessId,
    'business_name': 'Чайный дом Юйюань',
    'business_name_zh': '豫园茶馆',
    'location_id': '20000000-0000-4000-8000-000000000001',
    'location_name': 'Юйюань · Главный зал',
    'service_id': '30000000-0000-4000-8000-000000000001',
    'customer_name': 'Demo Traveler',
    'history': [
      {
        'id': 'h1',
        'next_status': 'PENDING',
        'previous_status': null,
        'reason': 'Created',
        'created_at': created.toIso8601String(),
      },
      {
        'id': 'h2',
        'next_status': 'CONFIRMED',
        'previous_status': 'PENDING',
        'reason': 'Confirmed by business',
        'created_at': created
            .add(const Duration(minutes: 18))
            .toIso8601String(),
      },
    ],
  };
}

List<Map<String, dynamic>> get previewBookingsMe => [
  {
    'id': kPreviewBookingId,
    'status': 'CONFIRMED',
    'confirmation_code': 'AT-DEMO001',
    'timezone': 'Asia/Shanghai',
    'starts_at': _soon.toIso8601String(),
    'party_size': 2,
    'total_minor': '33600',
    'discount_minor': '0',
    'currency': 'CNY',
    'business_id': kPreviewBusinessId,
    'business_name': 'Чайный дом Юйюань',
    'location_id': '20000000-0000-4000-8000-000000000001',
    'location_name': 'Юйюань · Главный зал',
    'service_id': '30000000-0000-4000-8000-000000000001',
  },
  {
    'id': '60000000-0000-4000-8000-000000000002',
    'status': 'COMPLETED',
    'confirmation_code': 'AT-DEMO002',
    'timezone': 'Asia/Shanghai',
    'starts_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 10))
        .toIso8601String(),
    'party_size': 3,
    'total_minor': '0',
    'discount_minor': '0',
    'currency': 'CNY',
    'business_id': kPreviewBusinessId,
    'business_name': 'Чайный дом Юйюань',
    'location_id': '20000000-0000-4000-8000-000000000001',
    'service_id': '30000000-0000-4000-8000-000000000001',
  },
  {
    'id': '60000000-0000-4000-8000-000000000003',
    'status': 'PENDING',
    'confirmation_code': 'AT-DEMO003',
    'timezone': 'Asia/Shanghai',
    'starts_at': DateTime.now()
        .toUtc()
        .add(const Duration(days: 5))
        .toIso8601String(),
    'party_size': 1,
    'total_minor': '12800',
    'discount_minor': '0',
    'currency': 'CNY',
    'business_id': '10000000-0000-4000-8000-000000000002',
    'business_name': 'Shanghai Noodle Bar',
    'location_id': '20000000-0000-4000-8000-000000000002',
    'service_id': '30000000-0000-4000-8000-000000000002',
  },
  {
    'id': '60000000-0000-4000-8000-000000000004',
    'status': 'CANCELLED_BY_CUSTOMER',
    'confirmation_code': 'AT-DEMO004',
    'timezone': 'Asia/Shanghai',
    'starts_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 3))
        .toIso8601String(),
    'party_size': 4,
    'total_minor': '52000',
    'discount_minor': '0',
    'currency': 'CNY',
    'business_id': kPreviewBusinessId,
    'business_name': 'Чайный дом Юйюань',
    'location_id': '20000000-0000-4000-8000-000000000001',
    'service_id': '30000000-0000-4000-8000-000000000001',
  },
];

List<Map<String, dynamic>> get previewCouponsDiscover => [
  {
    'id': kPreviewCouponId,
    'title': {
      'ru': '−20% на чайную церемонию',
      'en': '20% off tea ceremony',
      'zh-Hans': '茶道体验 8 折',
    },
    'description': {
      'ru': 'Скидка действует при бронировании услуги',
      'en': 'Discount applies when booking the service',
      'zh-Hans': '预订该服务时可享折扣',
    },
    'status': 'ACTIVE',
    'code': 'AT-TEA-20',
    'starts_at': DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String(),
    'expires_at': _couponExpiry.toIso8601String(),
    'claimed': false,
    'business_id': kPreviewBusinessId,
    'business_name': {
      'ru': 'Чайный дом Юйюань',
      'en': 'Yuyuan Cloud Tea House',
      'zh-Hans': '豫园云茶馆',
    },
    'discount_percentage': 20,
    'discount_minor': null,
    'currency': 'CNY',
    'terms': {
      'ru': 'Не суммируется с другими акциями. Один купон на визит.',
      'en': 'Cannot be stacked with other offers. One coupon per visit.',
      'zh-Hans': '不可与其他优惠叠加。每次到店限用一张。',
    },
    'maximum_discount_minor': 8000,
    'per_customer_limit': 1,
    'combinable': false,
  },
  {
    'id': '50000000-0000-4000-8000-000000000002',
    'title': {'ru': 'Скидка ¥50', 'en': '¥50 off', 'zh-Hans': '立减 ¥50'},
    'description': {
      'ru': 'На заказ от ¥200',
      'en': 'On orders from ¥200',
      'zh-Hans': '满 ¥200 可用',
    },
    'status': 'ACTIVE',
    'expires_at': DateTime.now()
        .toUtc()
        .add(const Duration(days: 14))
        .toIso8601String(),
    'claimed': false,
    'business_id': '10000000-0000-4000-8000-000000000002',
    'business_name': {
      'ru': 'Shanghai Noodle Bar',
      'en': 'Shanghai Noodle Bar',
      'zh-Hans': '上海面馆',
    },
    'discount_percentage': null,
    'discount_minor': 5000,
    'currency': 'CNY',
  },
];

List<Map<String, dynamic>> get previewCouponsMe => [
  {
    'id': kPreviewCouponId,
    'title': {
      'ru': '−20% на чайную церемонию',
      'en': '20% off tea ceremony',
      'zh-Hans': '茶道体验 8 折',
    },
    'description': {
      'ru': 'Скидка действует при бронировании услуги',
      'en': 'Discount applies when booking the service',
      'zh-Hans': '预订该服务时可享折扣',
    },
    'terms': {
      'ru': 'Не суммируется с другими акциями. Один купон на визит.',
      'en': 'Cannot be stacked with other offers. One coupon per visit.',
      'zh-Hans': '不可与其他优惠叠加。每次到店限用一张。',
    },
    'status': 'ACTIVE',
    'code': 'AT-TEA-20',
    'starts_at': DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String(),
    'expires_at': _couponExpiry.toIso8601String(),
    'claimed': true,
    'claim_status': 'CLAIMED',
    'claimed_at': DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
    'business_id': kPreviewBusinessId,
    'business_name': {
      'ru': 'Чайный дом Юйюань',
      'en': 'Yuyuan Cloud Tea House',
      'zh-Hans': '豫园云茶馆',
    },
    'discount_percentage': 20,
    'discount_minor': null,
    'currency': 'CNY',
    'minimum_spend_minor': 0,
    'maximum_discount_minor': 8000,
    'per_customer_limit': 1,
    'combinable': false,
  },
];

List<Map<String, dynamic>> get previewConversations => [
  {
    'id': kPreviewConversationId,
    'status': 'AWAITING_BUSINESS',
    'category': 'BOOKING_QUESTION',
    'last_message': 'Здравствуйте! Можно прийти на 15 минут раньше?',
    'unread_count': 1,
    'business_id': kPreviewBusinessId,
    'business_name': 'Чайный дом Юйюань',
    'subject': 'Можно прийти раньше?',
    'peer_online': true,
    'peer_last_seen_at': DateTime.now().toUtc().toIso8601String(),
  },
];

Map<String, dynamic> get previewConversationDetail => {
  'id': kPreviewConversationId,
  'status': 'AWAITING_BUSINESS',
  'category': 'BOOKING_QUESTION',
  'subject': 'Можно прийти раньше?',
  'business_id': kPreviewBusinessId,
  'business_name': 'Чайный дом Юйюань',
  'peer_online': true,
  'peer_last_seen_at': DateTime.now().toUtc().toIso8601String(),
  'business_last_read_at': null,
};

List<Map<String, dynamic>> get previewMessages => [
  {
    'id': '80000000-0000-4000-8000-000000000001',
    'body': 'Здравствуйте! Можно прийти на 15 минут раньше?',
    'sender_role': 'CUSTOMER',
    'sent_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 12))
        .toIso8601String(),
    'sequence_number': 1,
    'attachments': <dynamic>[],
  },
  {
    'id': '80000000-0000-4000-8000-000000000002',
    'body': 'Да, конечно — ждем вас!',
    'sender_role': 'BUSINESS',
    'sent_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 5))
        .toIso8601String(),
    'sequence_number': 2,
    'attachments': <dynamic>[],
  },
];

List<Map<String, dynamic>> get previewNotifications => [
  {
    'id': '90000000-0000-4000-8000-000000000001',
    'type': 'BOOKING_CONFIRMED',
    'title': 'Бронирование подтверждено',
    'body': 'AT-DEMO001 подтверждено чайным домом Юйюань.',
    'created_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 2))
        .toIso8601String(),
    'read_at': null,
    'data_json': {
      'deepLink': '/bookings/$kPreviewBookingId',
      'bookingId': kPreviewBookingId,
    },
  },
  {
    'id': '90000000-0000-4000-8000-000000000002',
    'type': 'UNREAD_MESSAGE',
    'title': 'Новое сообщение',
    'body': 'Чайный дом Юйюань ответил в чате.',
    'created_at': DateTime.now()
        .toUtc()
        .subtract(const Duration(minutes: 8))
        .toIso8601String(),
    'read_at': null,
    'data_json': {
      'deepLink': '/messages/$kPreviewConversationId',
      'conversationId': kPreviewConversationId,
    },
  },
];

List<Map<String, dynamic>> get previewServices => [
  {
    'id': '30000000-0000-4000-8000-000000000001',
    'name': {'ru': 'Чайная церемония', 'en': 'Tea ceremony', 'zh-Hans': '茶道体验'},
    'description': {'ru': 'Традиционная церемония'},
    'duration_minutes': 60,
    'price_minor': 16800,
    'currency': 'CNY',
    'maximum_participants': 8,
    'requires_staff': false,
  },
  {
    'id': '30000000-0000-4000-8000-000000000002',
    'name': {
      'ru': 'Столик в чайном доме',
      'en': 'Tea house table',
      'zh-Hans': '茶馆订座',
    },
    'description': {},
    'duration_minutes': 90,
    'price_minor': 0,
    'currency': 'CNY',
    'maximum_participants': 12,
    'requires_staff': false,
  },
];

List<Map<String, dynamic>> get previewLocations => [
  {
    'id': '20000000-0000-4000-8000-000000000001',
    'name': 'Юйюань · Главный зал',
    'address': '上海市黄浦区方浜中路265号',
    'capacity': 40,
  },
  {
    'id': '20000000-0000-4000-8000-000000000002',
    'name': 'Юйюань · Сад',
    'address': '上海市黄浦区方浜中路267号',
    'capacity': 18,
  },
];

Map<String, dynamic> previewWalletStatus({required bool appleConfigured}) => {
  'appleConfigured': appleConfigured,
  'googleConfigured': false,
  'googleEnabled': false,
};
