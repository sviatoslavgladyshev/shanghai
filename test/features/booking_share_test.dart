import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_api.dart';
import 'package:mvp/features/platform/booking_detail_ui.dart';

class _FakeShareApi implements PlatformApi {
  @override
  Future<dynamic> post(String path, {Object? body, String? idempotencyKey}) async {
    return {
      'token': 'tok1234567890123456',
      'shareUrl': 'http://localhost:3002/b/tok1234567890123456',
      'shareText':
          'Demo Cafe\ncode\n\nhttp://localhost:3002/b/tok1234567890123456',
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
  Future<dynamic> patch(String path, {Object? body}) => throw UnimplementedError();
  @override
  Future<dynamic> postPublic(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> put(String path, {Object? body}) => throw UnimplementedError();
}

class _FailingShareApi implements PlatformApi {
  @override
  Future<dynamic> post(String path, {Object? body, String? idempotencyKey}) async {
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
  Future<dynamic> patch(String path, {Object? body}) => throw UnimplementedError();
  @override
  Future<dynamic> postPublic(String path, {Object? body}) =>
      throw UnimplementedError();
  @override
  Future<dynamic> put(String path, {Object? body}) => throw UnimplementedError();
}

void main() {
  test('resolveBookingShareText uses backend URL when share API succeeds', () async {
    final text = await resolveBookingShareText(
      bookingId: '11111111-1111-4111-8111-111111111111',
      businessName: 'Demo Cafe',
      code: 'AT-TEST',
      startsAt: DateTime.utc(2026, 8, 1, 10),
      partySize: 2,
      api: _FakeShareApi(),
    );
    expect(text, contains('http://localhost:3002/b/tok1234567890123456'));
  });

  test('resolveBookingShareText falls back when share API fails', () async {
    final text = await resolveBookingShareText(
      bookingId: '11111111-1111-4111-8111-111111111111',
      businessName: 'Demo Cafe',
      code: 'AT-TEST',
      startsAt: null,
      partySize: 2,
      api: _FailingShareApi(),
    );
    expect(text, contains('Demo Cafe'));
    expect(text, contains('AT-TEST'));
    expect(text.contains('http://'), isFalse);
  });
}
