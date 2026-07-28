import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_models.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.ru);
  });
  test('parses booking money and lifecycle fields from the API', () {
    final booking = BookingSummary.fromJson({
      'id': 'booking-1',
      'status': 'CONFIRMED',
      'confirmation_code': 'AT-12345678',
      'timezone': 'Asia/Shanghai',
      'starts_at': '2026-08-01T10:00:00.000Z',
      'total_minor': '16800',
      'discount_minor': '2000',
      'party_size': 2,
      'currency': 'CNY',
    });
    expect(booking.totalMinor, 16800);
    expect(booking.discountMinor, 2000);
    expect(booking.status, 'CONFIRMED');
  });

  test('uses Russian coupon title and claim state', () {
    final coupon = CouponSummary.fromJson({
      'id': 'coupon-1',
      'title': {'ru': 'Скидка 20%', 'en': '20% off'},
      'status': 'ACTIVE',
      'expires_at': '2026-09-01T00:00:00.000Z',
      'claimed': true,
      'discount_percentage': 20,
      'currency': 'CNY',
    });
    expect(coupon.title, 'Скидка 20%');
    expect(coupon.claimed, isTrue);
    expect(coupon.valueLabel, '−20%');
  });

  test('formats fixed coupon discount as currency', () {
    final coupon = CouponSummary.fromJson({
      'id': 'coupon-2',
      'title': {'ru': 'Скидка ¥50'},
      'status': 'ACTIVE',
      'expires_at': '2026-09-01T00:00:00.000Z',
      'claimed': false,
      'discount_minor': 5000,
      'currency': 'CNY',
    });
    expect(coupon.valueLabel, '−¥50');
  });

  test('strips duplicated discount from coupon offer title', () {
    final coupon = CouponSummary.fromJson({
      'id': 'coupon-3',
      'title': {
        'ru': '−20% на чайную церемонию',
        'en': '20% off tea ceremony',
        'zh-Hans': '茶道体验 8 折',
      },
      'status': 'ACTIVE',
      'expires_at': '2026-08-27T00:00:00.000Z',
      'claimed': false,
      'discount_percentage': 20,
      'business_name': {
        'ru': 'Чайный дом Юйюань',
        'en': 'Yuyuan Cloud Tea House',
        'zh-Hans': '豫园云茶馆',
      },
    });
    expect(coupon.valueLabel, '−20%');
    expect(coupon.offerTitle, 'Чайную церемонию');
    expect(coupon.businessName, 'Чайный дом Юйюань');
    expect(coupon.initials, 'ЧД');
    expect(coupon.uiState, CouponUiState.available);
  });

  test('resolves coupon copy for English and Chinese', () async {
    final coupon = CouponSummary.fromJson({
      'id': 'coupon-3b',
      'title': {
        'ru': '−20% на чайную церемонию',
        'en': '20% off tea ceremony',
        'zh-Hans': '茶道体验特惠',
      },
      'description': {
        'ru': 'Скидка действует при бронировании услуги',
        'en': 'Discount applies when booking the service',
        'zh-Hans': '预订该服务时可享折扣',
      },
      'status': 'ACTIVE',
      'expires_at': '2026-08-27T00:00:00.000Z',
      'claimed': false,
      'discount_percentage': 20,
      'business_name': {
        'ru': 'Чайный дом Юйюань',
        'en': 'Yuyuan Cloud Tea House',
        'zh-Hans': '豫园云茶馆',
      },
    });

    await DiscoveryPreferences.instance.setLanguage(AppLanguage.en);
    expect(coupon.title, '20% off tea ceremony');
    expect(coupon.offerTitle, 'Tea ceremony');
    expect(coupon.description, 'Discount applies when booking the service');
    expect(coupon.businessName, 'Yuyuan Cloud Tea House');

    await DiscoveryPreferences.instance.setLanguage(AppLanguage.zh);
    expect(coupon.title, '茶道体验特惠');
    expect(coupon.description, '预订该服务时可享折扣');
    expect(coupon.businessName, '豫园云茶馆');

    await DiscoveryPreferences.instance.setLanguage(AppLanguage.ru);
  });

  test('maps claimed and expired coupon UI states', () {
    final saved = CouponSummary.fromJson({
      'id': 'coupon-4',
      'title': {'ru': 'Купон'},
      'status': 'ACTIVE',
      'expires_at': '2026-09-01T00:00:00.000Z',
      'claimed': true,
      'claim_status': 'CLAIMED',
    });
    expect(saved.uiState, CouponUiState.saved);

    final used = CouponSummary.fromJson({
      'id': 'coupon-5',
      'title': {'ru': 'Купон'},
      'status': 'ACTIVE',
      'expires_at': '2026-09-01T00:00:00.000Z',
      'claimed': true,
      'claim_status': 'REDEEMED',
    });
    expect(used.uiState, CouponUiState.used);

    final expired = CouponSummary.fromJson({
      'id': 'coupon-6',
      'title': {'ru': 'Купон'},
      'status': 'ACTIVE',
      'expires_at': '2020-01-01T00:00:00.000Z',
      'claimed': false,
    });
    expect(expired.uiState, CouponUiState.expired);
  });

  test('parses conversation unread count from PostgreSQL strings', () {
    final conversation = ConversationSummary.fromJson({
      'id': 'conversation-1',
      'status': 'AWAITING_BUSINESS',
      'category': 'BOOKING_QUESTION',
      'last_message': 'Можно прийти раньше?',
      'unread_count': '3',
      'business_name': 'Tea House',
      'subject': 'Написать бизнесу',
    });
    expect(conversation.unreadCount, 3);
    expect(conversation.title, 'Tea House');
  });

  test('parses notification deep-link metadata', () {
    final notification = NotificationSummary.fromJson({
      'id': 'notification-1',
      'type': 'BOOKING_CONFIRMED',
      'title': 'Подтверждено',
      'body': 'Бизнес подтвердил бронирование',
      'created_at': '2026-07-24T00:00:00.000Z',
      'read_at': null,
      'data_json': {'deepLink': '/bookings/booking-1'},
    });
    expect(notification.read, isFalse);
    expect(notification.data['deepLink'], '/bookings/booking-1');
  });
}
