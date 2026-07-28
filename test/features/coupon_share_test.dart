import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_api.dart';
import 'package:mvp/features/platform/booking_detail_ui.dart';

class _FakeCouponShareApi implements PlatformApi {
  @override
  Future<dynamic> post(
    String path, {
    Object? body,
    String? idempotencyKey,
  }) async {
    return {
      'token': 'tok1234567890123456',
      'shareUrl': 'http://localhost:3002/c/tok1234567890123456',
      'shareText':
          'Yuyuan Cloud Tea House\n'
          '−20% · Tea ceremony\n'
          'Код: AT-TEA-20\n'
          'До: 27 августа 2026\n'
          '\n'
          'http://localhost:3002/c/tok1234567890123456',
    };
  }

  @override
  Future<dynamic> delete(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      throw UnimplementedError();
  @override
  Future<List<int>> getBytes(String path) => throw UnimplementedError();
  @override
  Future<dynamic> getPublic(String path, {Map<String, String>? query}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> patch(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> postPublic(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> put(String path, {Object? body}) =>
      throw UnimplementedError();
}

class _FailingCouponShareApi implements PlatformApi {
  @override
  Future<dynamic> post(
    String path, {
    Object? body,
    String? idempotencyKey,
  }) async {
    throw const PlatformApiException('DOWN', 'offline', 503);
  }

  @override
  Future<dynamic> delete(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      throw UnimplementedError();
  @override
  Future<List<int>> getBytes(String path) => throw UnimplementedError();
  @override
  Future<dynamic> getPublic(String path, {Map<String, String>? query}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> patch(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> postPublic(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> put(String path, {Object? body}) =>
      throw UnimplementedError();
}

void main() {
  test('resolveCouponShareText uses backend payload when share API succeeds', () async {
    final text = await resolveCouponShareText(
      couponId: '50000000-0000-4000-8000-000000000001',
      title: 'Tea ceremony',
      businessName: 'Yuyuan Cloud Tea House',
      discountLabel: '−20%',
      code: 'AT-TEA-20',
      expiresAt: DateTime.utc(2026, 8, 27),
      api: _FakeCouponShareApi(),
    );
    expect(text, contains('Yuyuan Cloud Tea House'));
    expect(text, contains('−20%'));
    expect(text, contains('AT-TEA-20'));
    expect(text, contains('http://localhost:3002/c/tok1234567890123456'));
  });

  test('resolveCouponShareText falls back when share API fails', () async {
    final text = await resolveCouponShareText(
      couponId: '50000000-0000-4000-8000-000000000001',
      title: 'Tea ceremony',
      businessName: 'Yuyuan Cloud Tea House',
      discountLabel: '−20%',
      code: 'AT-TEA-20',
      expiresAt: DateTime.utc(2026, 8, 27),
      api: _FailingCouponShareApi(),
    );
    expect(text, contains('Yuyuan Cloud Tea House'));
    expect(text, contains('−20%'));
    expect(text, contains('AT-TEA-20'));
    expect(text.contains('http://'), isFalse);
  });
}
