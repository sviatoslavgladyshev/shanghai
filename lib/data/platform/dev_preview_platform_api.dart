import 'dart:convert';

import 'package:flutter/services.dart';

import '../discovery/business.dart';
import '../discovery/demo_businesses.dart';
import 'dev_preview_platform_data.dart';
import 'platform_api.dart';

/// In-memory Platform API used when `APP_ENV=dev_preview`.
class DevPreviewPlatformApi implements PlatformApi {
  DevPreviewPlatformApi._();
  static final DevPreviewPlatformApi instance = DevPreviewPlatformApi._();

  final List<Map<String, dynamic>> _bookings = previewBookingsMe
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final List<Map<String, dynamic>> _couponsDiscover = previewCouponsDiscover
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final List<Map<String, dynamic>> _couponsMe = previewCouponsMe
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final List<Map<String, dynamic>> _conversations = previewConversations
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final List<Map<String, dynamic>> _messages = previewMessages
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final List<Map<String, dynamic>> _notifications = previewNotifications
      .map((row) => Map<String, dynamic>.from(row))
      .toList();

  String _meDisplayName = 'Demo Traveler';
  String? _meDestinationCity;
  List<String> _meInterests = const [];
  bool _meOnboardingCompleted = false;

  Map<String, dynamic> _bookingById(String id) {
    Map<String, dynamic>? summary;
    for (final row in _bookings) {
      if (row['id'] == id) {
        summary = row;
        break;
      }
    }
    final detail = previewBookingDetail(
      id: id,
      status: summary?['status']?.toString() ?? 'CONFIRMED',
    );
    if (summary != null) {
      detail['confirmation_code'] = summary['confirmation_code'];
      detail['starts_at'] = summary['starts_at'];
      detail['party_size'] = summary['party_size'];
      detail['total_minor'] = summary['total_minor'];
    }
    return detail;
  }

  @override
  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    return _handle('GET', path, query: query);
  }

  @override
  Future<dynamic> getPublic(String path, {Map<String, String>? query}) async {
    return _handle('GET', path, query: query);
  }

  @override
  Future<dynamic> post(
    String path, {
    Object? body,
    String? idempotencyKey,
  }) async {
    return _handle('POST', path, body: body);
  }

  @override
  Future<dynamic> postPublic(String path, {Object? body}) async {
    return _handle('POST', path, body: body);
  }

  @override
  Future<dynamic> put(String path, {Object? body}) async {
    return _handle('PUT', path, body: body);
  }

  @override
  Future<dynamic> patch(String path, {Object? body}) async {
    return _handle('PATCH', path, body: body);
  }

  @override
  Future<dynamic> delete(String path, {Object? body}) async {
    return _handle('DELETE', path, body: body);
  }

  @override
  Future<List<int>> getBytes(String path) async {
    final normalized = path.startsWith('/') ? path : '/$path';
    // Signed sample passes so Apple Wallet can be exercised in preview on device.
    if (normalized.endsWith('.pkpass') ||
        normalized.contains('/apple.pkpass')) {
      final asset = normalized.contains('/coupons/')
          ? 'assets/wallet/preview-coupon.pkpass'
          : 'assets/wallet/preview-booking.pkpass';
      final data = await rootBundle.load(asset);
      return data.buffer.asUint8List();
    }
    if (normalized.endsWith('/calendar.ics')) {
      const ics =
          'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\n'
          'UID:preview@ateno.china\r\nSUMMARY:Ateno preview\r\n'
          'END:VEVENT\r\nEND:VCALENDAR\r\n';
      return utf8.encode(ics);
    }
    throw PlatformApiException(
      'PREVIEW_BYTES_UNAVAILABLE',
      'Dev preview has no binary fixture for GET $normalized',
      404,
    );
  }

  Future<dynamic> _handle(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final normalized = path.startsWith('/') ? path : '/$path';
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();

    if (method == 'GET' && normalized == '/map/config') {
      return {'enabled': false, 'webKey': null, 'securityCode': null};
    }
    if (method == 'GET' && normalized == '/bookings/me') {
      return List<Map<String, dynamic>>.from(_bookings);
    }
    if (method == 'GET' && segments.length == 2 && segments[0] == 'bookings') {
      return _bookingById(segments[1]);
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'bookings' &&
        segments[2] == 'cancel') {
      final id = segments[1];
      for (final row in _bookings) {
        if (row['id'] == id) row['status'] = 'CANCELLED';
      }
      return _bookingById(id);
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'bookings' &&
        segments[2] == 'reschedule') {
      final id = segments[1];
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      final startsAt = map['startsAt']?.toString();
      for (final row in _bookings) {
        if (row['id'] == id && startsAt != null) {
          row['starts_at'] = startsAt;
          row['status'] = 'CONFIRMED';
        }
      }
      return _bookingById(id);
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'bookings' &&
        segments[2] == 'join-waitlist') {
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      return {
        'id': 'waitlist-${DateTime.now().microsecondsSinceEpoch}',
        'status': 'WAITING',
        'preferred_date': map['preferredDate'],
        'party_size': map['partySize'] ?? 1,
      };
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'bookings' &&
        segments[2] == 'share') {
      final id = segments[1];
      final booking = _bookingById(id);
      final token = 'preview${id.replaceAll('-', '').substring(0, 16)}';
      final shareUrl = 'http://localhost:3002/b/$token';
      final when = booking['starts_at']?.toString() ?? '';
      return {
        'token': token,
        'shareUrl': shareUrl,
        'shareText':
            '${booking['business_name'] ?? 'Ateno'}\n$when\n${booking['confirmation_code'] ?? ''}\n\n$shareUrl',
        'icsPath': '/bookings/$id/calendar.ics',
      };
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'coupons' &&
        segments[2] == 'share') {
      final id = segments[1];
      final token = 'preview${id.replaceAll('-', '').substring(0, 16)}';
      final shareUrl = 'http://localhost:3002/c/$token';
      Map<String, dynamic>? coupon;
      for (final row in [..._couponsMe, ..._couponsDiscover]) {
        if (row['id'] == id) {
          coupon = row;
          row['share_token'] = token;
          break;
        }
      }
      coupon ??= Map<String, dynamic>.from(previewCouponsMe.first);
      coupon['share_token'] = token;
      String pickLocalized(dynamic value, String fallback) {
        if (value is Map) {
          for (final key in const ['ru', 'en', 'zh-Hans', 'zh']) {
            final entry = value[key]?.toString().trim();
            if (entry != null && entry.isNotEmpty) return entry;
          }
          for (final entry in value.values) {
            final text = entry?.toString().trim() ?? '';
            if (text.isNotEmpty) return text;
          }
        }
        final text = value?.toString().trim() ?? '';
        return text.isEmpty ? fallback : text;
      }

      final business = pickLocalized(coupon['business_name'], 'Ateno');
      final title = pickLocalized(coupon['title'], 'Ateno coupon');
      final percentage = coupon['discount_percentage'];
      final discount = percentage == null
          ? null
          : '−${percentage.toString().replaceAll(RegExp(r'\.0$'), '')}%';
      final code = coupon['code']?.toString();
      final expires = coupon['expires_at']?.toString() ?? '';
      final shareLines = <String>[
        business,
        [?discount, title].join(' · '),
        if (code != null && code.isNotEmpty) 'Код: $code',
        if (expires.isNotEmpty) 'До: $expires',
        '',
        shareUrl,
      ];
      return {
        'token': token,
        'shareUrl': shareUrl,
        'shareText': shareLines.join('\n'),
      };
    }

    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'public' &&
        segments[1] == 'coupons') {
      final token = segments[2];
      Map<String, dynamic>? coupon;
      for (final row in [..._couponsMe, ..._couponsDiscover]) {
        if (row['share_token'] == token) {
          coupon = row;
          break;
        }
      }
      if (coupon == null) {
        throw const PlatformApiException(
          'SHARE_NOT_FOUND',
          'Shared coupon was not found.',
          404,
        );
      }
      String pickLocalized(dynamic value, String fallback) {
        if (value is Map) {
          for (final key in const ['ru', 'en', 'zh-Hans', 'zh']) {
            final entry = value[key]?.toString().trim();
            if (entry != null && entry.isNotEmpty) return entry;
          }
        }
        final text = value?.toString().trim() ?? '';
        return text.isEmpty ? fallback : text;
      }

      final percentage = coupon['discount_percentage'];
      return {
        'title': pickLocalized(coupon['title'], 'Ateno coupon'),
        'description': pickLocalized(coupon['description'], ''),
        'businessName': pickLocalized(coupon['business_name'], 'Ateno'),
        'type': coupon['type'] ?? 'PERCENTAGE_DISCOUNT',
        'status': coupon['status'] ?? 'ACTIVE',
        'code': coupon['code'],
        'discountLabel': percentage == null
            ? null
            : '−${percentage.toString().replaceAll(RegExp(r'\.0$'), '')}%',
        'startsAt':
            coupon['starts_at'] ?? DateTime.now().toUtc().toIso8601String(),
        'expiresAt': coupon['expires_at'],
        'expiresLabel': coupon['expires_at']?.toString(),
        'termsExcerpt': pickLocalized(coupon['terms'], ''),
      };
    }

    if (method == 'GET' && normalized == '/coupons/me') {
      return List<Map<String, dynamic>>.from(_couponsMe);
    }
    if (method == 'GET' &&
        segments.length == 2 &&
        segments[0] == 'coupons' &&
        segments[1] != 'me') {
      final id = segments[1];
      for (final row in [..._couponsMe, ..._couponsDiscover]) {
        if (row['id'] == id) return Map<String, dynamic>.from(row);
      }
      throw const PlatformApiException(
        'COUPON_NOT_FOUND',
        'Coupon was not found.',
        404,
      );
    }
    if (method == 'GET' && normalized == '/coupons') {
      final businessId = query?['businessId'];
      if (businessId == null || businessId.isEmpty) {
        return List<Map<String, dynamic>>.from(_couponsDiscover);
      }
      return _couponsDiscover
          .where((row) => row['business_id'] == businessId)
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'coupons' &&
        segments[2] == 'claim') {
      final id = segments[1];
      for (final row in _couponsDiscover) {
        if (row['id'] == id) {
          row['claimed'] = true;
          row['claim_status'] = 'CLAIMED';
          row['claimed_at'] ??= DateTime.now().toUtc().toIso8601String();
        }
      }
      final claimed = _couponsDiscover.firstWhere(
        (row) => row['id'] == id,
        orElse: () => previewCouponsDiscover.first,
      );
      if (!_couponsMe.any((row) => row['id'] == id)) {
        _couponsMe.add({
          ...claimed,
          'claimed': true,
          'claim_status': 'CLAIMED',
          'claimed_at':
              claimed['claimed_at'] ?? DateTime.now().toUtc().toIso8601String(),
        });
      }
      return {'ok': true};
    }
    if (method == 'DELETE' &&
        segments.length == 3 &&
        segments[0] == 'coupons' &&
        segments[2] == 'claim') {
      final id = segments[1];
      _couponsMe.removeWhere((row) => row['id'] == id);
      for (final row in _couponsDiscover) {
        if (row['id'] == id) {
          row['claimed'] = false;
          row.remove('claim_status');
          row.remove('claimed_at');
        }
      }
      return {'couponId': id, 'status': 'REMOVED'};
    }

    if (method == 'GET' && normalized == '/conversations') {
      final archived = query?['archived'] == 'true';
      return _conversations
          .where((row) => (row['archived'] == true) == archived)
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }
    if (method == 'GET' &&
        segments.length == 2 &&
        segments[0] == 'conversations') {
      return Map<String, dynamic>.from(previewConversationDetail)
        ..['id'] = segments[1];
    }
    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'conversations' &&
        segments[2] == 'messages') {
      return List<Map<String, dynamic>>.from(_messages);
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'conversations' &&
        segments[2] == 'read') {
      for (final row in _conversations) {
        if (row['id'] == segments[1]) row['unread_count'] = 0;
      }
      return {'ok': true};
    }
    if ((method == 'POST' || method == 'DELETE') &&
        segments.length == 3 &&
        segments[0] == 'conversations' &&
        const {'pin', 'archive', 'unarchive', 'hide'}.contains(segments[2])) {
      final id = segments[1];
      final action = segments[2];
      if (action == 'hide') {
        _conversations.removeWhere((row) => row['id'] == id);
      } else {
        for (final row in _conversations) {
          if (row['id'] != id) continue;
          if (action == 'pin') {
            row['pinned'] = method == 'POST';
          }
          if (action == 'archive') row['archived'] = true;
          if (action == 'unarchive') row['archived'] = false;
        }
      }
      return {'ok': true};
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'conversations' &&
        segments[2] == 'messages') {
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      final message = {
        'id':
            '80000000-0000-4000-8000-${DateTime.now().microsecondsSinceEpoch}',
        'body': map['body']?.toString() ?? '',
        'sender_role': 'CUSTOMER',
        'sent_at': DateTime.now().toUtc().toIso8601String(),
        'sequence_number': _messages.length + 1,
        'attachments': <dynamic>[],
      };
      _messages.add(message);
      return message;
    }
    if (method == 'PATCH' &&
        segments.length == 4 &&
        segments[0] == 'conversations' &&
        segments[2] == 'messages') {
      final id = segments[3];
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      for (final row in _messages) {
        if (row['id'] == id) {
          row['body'] = map['body'] ?? row['body'];
          row['edited_at'] = DateTime.now().toUtc().toIso8601String();
        }
      }
      return {'ok': true};
    }
    if (method == 'DELETE' &&
        segments.length == 4 &&
        segments[0] == 'conversations' &&
        segments[2] == 'messages') {
      _messages.removeWhere((row) => row['id'] == segments[3]);
      return {'ok': true};
    }
    if (method == 'POST' && normalized == '/conversations') {
      final created = {
        'id':
            '70000000-0000-4000-8000-${DateTime.now().microsecondsSinceEpoch}',
        'status': 'OPEN',
        'category': 'GENERAL',
        'last_message': '',
        'unread_count': 0,
        'business_id': kPreviewBusinessId,
        'business_name': 'Чайный дом Юйюань',
        'subject': 'Новый диалог',
      };
      _conversations.insert(0, created);
      return created;
    }

    if (method == 'POST' && normalized == '/presence/heartbeat') {
      return {'ok': true};
    }

    if (method == 'GET' && normalized == '/notifications') {
      return List<Map<String, dynamic>>.from(_notifications);
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'notifications' &&
        segments[2] == 'read') {
      final id = segments[1];
      for (final row in _notifications) {
        if (row['id'] == id) {
          row['read_at'] = DateTime.now().toUtc().toIso8601String();
        }
      }
      return {'ok': true};
    }

    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'services') {
      return List<Map<String, dynamic>>.from(previewServices);
    }
    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'locations') {
      return List<Map<String, dynamic>>.from(previewLocations);
    }
    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'coupons') {
      return List<Map<String, dynamic>>.from(_couponsDiscover);
    }
    if (method == 'GET' &&
        segments.length >= 3 &&
        segments[0] == 'businesses' &&
        segments.contains('staff')) {
      return <Map<String, dynamic>>[];
    }
    if (method == 'GET' && normalized.contains('/availability')) {
      final day = DateTime.now().toUtc().add(const Duration(days: 1));
      String isoAt(int hour) {
        final at = DateTime.utc(day.year, day.month, day.day, hour);
        return at.toIso8601String();
      }

      return {
        'timezone': 'Asia/Shanghai',
        'slots': [
          {'startsAt': isoAt(10), 'endsAt': isoAt(11)},
          {'startsAt': isoAt(14), 'endsAt': isoAt(15)},
          {'startsAt': isoAt(18), 'endsAt': isoAt(19)},
        ],
      };
    }
    if (method == 'POST' && normalized.contains('/preview')) {
      return {
        'subtotal_minor': 16800,
        'discount_minor': 0,
        'total_minor': 16800,
        'currency': 'CNY',
      };
    }
    if (method == 'POST' &&
        (normalized == '/bookings' || normalized.endsWith('/bookings'))) {
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      final startsAt = map['startsAt']?.toString() ?? _soonSlotIso(10);
      final partySize = int.tryParse(map['partySize']?.toString() ?? '') ?? 2;
      final created = {
        'id':
            '60000000-0000-4000-8000-${DateTime.now().microsecondsSinceEpoch}',
        'status': 'PENDING',
        'confirmation_code': 'AT-PREV${_bookings.length + 1}',
        'timezone': 'Asia/Shanghai',
        'starts_at': startsAt,
        'party_size': partySize,
        'total_minor': '0',
        'discount_minor': '0',
        'currency': 'CNY',
        'business_id': map['businessId'] ?? kPreviewBusinessId,
        'business_name': 'Чайный дом Юйюань',
        'location_id': map['locationId'],
        'service_id': map['serviceId'],
      };
      _bookings.insert(0, created);
      return created;
    }

    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'wallet' &&
        (segments[1] == 'bookings' || segments[1] == 'coupons')) {
      return previewWalletStatus(appleConfigured: true);
    }

    if (method == 'POST' && normalized == '/events/batch') {
      final events = body is Map ? body['events'] : null;
      final count = events is List ? events.length : 0;
      return {'accepted': count};
    }

    if (method == 'GET' && normalized == '/directory/posts') {
      return [
        {
          'id': '20000000-0000-4000-8000-000000000001',
          'businessId': kDemoTeaHouseId,
          'businessName': 'Чайный дом Юйюань',
          'kind': 'event',
          'title': 'Вечер чайной церемонии',
          'body': 'Каждую пятницу в 19:00 — дегустация улунов.',
          'locationText': 'Зал у сада',
        },
        {
          'id': '20000000-0000-4000-8000-000000000002',
          'businessId': kDemoCafeId,
          'businessName': 'Кафе на набережной',
          'kind': 'promo',
          'title': 'Кофе + десерт −20%',
          'body': 'До конца недели для гостей Ateno.',
        },
      ];
    }

    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'posts') {
      final businessId = segments[1];
      return [
        {
          'id': '20000000-0000-4000-8000-000000000010',
          'businessId': businessId,
          'kind': 'announcement',
          'title': 'Мы открыты для гостей',
          'body': 'Бронируйте столик в приложении Ateno.',
        },
      ];
    }

    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'conversations' &&
        segments[2] == 'typing') {
      return {'typing': body is Map ? body['typing'] == true : false};
    }

    if (method == 'GET' && normalized == '/directory/businesses') {
      final q = (query?['q'] ?? '').trim().toLowerCase();
      final city = (query?['city'] ?? '').trim().toLowerCase();
      final category = (query?['category'] ?? '').trim().toLowerCase();
      final rows =
          kDemoBusinesses
              .where((b) {
                if (city.isNotEmpty) {
                  final hay =
                      '${b.city} ${b.translatedAddress} ${b.chineseAddress}'
                          .toLowerCase();
                  if (!hay.contains(city)) return false;
                }
                if (category.isNotEmpty &&
                    !b.category.toLowerCase().contains(category)) {
                  return false;
                }
                if (q.isEmpty) return true;
                final haystack = [
                  b.name.ru,
                  b.name.zhHans,
                  b.name.en,
                  b.category,
                  b.city,
                  b.district,
                  b.metro,
                  b.description.ru,
                  ...b.tags,
                ].join(' ').toLowerCase();
                return haystack.contains(q);
              })
              .map(
                (b) => {
                  'id': b.id,
                  'name': b.name.ru,
                  'description': b.description.ru,
                  'address': b.translatedAddress,
                  'city': b.city,
                  'category': b.category,
                  'locationName': b.metro,
                  'latitude': b.latitude,
                  'longitude': b.longitude,
                  'verificationState': switch (b.verification) {
                    VerificationStatus.verified => 'APPROVED',
                    VerificationStatus.pending => 'PENDING',
                    VerificationStatus.unverified => 'UNVERIFIED',
                  },
                  'servicesCount': 2,
                  'catalogsCount': 1,
                  'couponsCount': 1,
                  'likeCount': b.likeCount,
                  'rating': b.rating,
                  'reviewCount': b.reviewCount,
                  'peerLikeCount': b.peerLikeCount,
                  'peerRating': b.peerRating,
                  'peerReviewCount': b.peerReviewCount,
                  'score': b.score ?? 0,
                },
              )
              .toList()
            ..sort(
              (a, b) => ((b['score'] as num?) ?? 0).compareTo(
                (a['score'] as num?) ?? 0,
              ),
            );
      return rows;
    }
    if (method == 'GET' && normalized == '/directory/facets') {
      return {
        'cities': [
          {'name': 'Шанхай'},
          {'name': 'Шэньчжэнь'},
        ],
        'categories': [
          {'name': 'Кафе'},
          {'name': 'Клиники'},
        ],
      };
    }

    if (method == 'GET' && normalized == '/me/business-favorites') {
      return [
        {'id': kDemoTeaHouseId, 'name': 'Чайный дом Юйюань'},
      ];
    }
    if (method == 'PUT' &&
        segments.length == 3 &&
        segments[0] == 'me' &&
        segments[1] == 'business-favorites') {
      return {'ok': true};
    }
    if (method == 'DELETE' &&
        segments.length == 3 &&
        segments[0] == 'me' &&
        segments[1] == 'business-favorites') {
      return {'ok': true};
    }
    if (method == 'GET' && normalized == '/me/business-likes') {
      return [
        {'id': kDemoTeaHouseId, 'name': 'Чайный дом Юйюань'},
      ];
    }
    if (method == 'PUT' &&
        segments.length == 3 &&
        segments[0] == 'me' &&
        segments[1] == 'business-likes') {
      return {'ok': true};
    }
    if (method == 'DELETE' &&
        segments.length == 3 &&
        segments[0] == 'me' &&
        segments[1] == 'business-likes') {
      return {'ok': true};
    }
    if (method == 'GET' && normalized == '/me/business-reviews') {
      return [
        {
          'id': 'br-preview-1',
          'business_id': kDemoTeaHouseId,
          'business_name': 'Чайный дом Юйюань',
          'rating': 5,
          'body': 'Отличный чайный дом — спокойно и вкусно.',
          'language': 'ru',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        },
      ];
    }
    if (method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'reviews') {
      return [
        {
          'id': 'br-preview-1',
          'rating': 5,
          'body': 'Отличный чайный дом — спокойно и вкусно.',
          'language': 'ru',
          'display_name': 'Demo Traveler',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        },
      ];
    }
    if (method == 'POST' &&
        segments.length == 3 &&
        segments[0] == 'businesses' &&
        segments[2] == 'reviews') {
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      return {
        'id': 'br-preview-${DateTime.now().microsecondsSinceEpoch}',
        'business_id': segments[1],
        'rating': map['rating'] ?? 5,
        'body': map['body'],
        'language': map['language'] ?? 'ru',
      };
    }

    if (method == 'POST' && normalized.contains('/attachments')) {
      return {
        'attachmentId': 'att-preview-1',
        'uploadUrl': 'https://example.invalid/upload',
        'id': 'att-preview-1',
      };
    }
    if (method == 'POST' && normalized == '/me/avatar/presign') {
      return {
        'key': 'pending/2026-07-27/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        'uploadUrl': 'https://example.invalid/upload',
        'expiresIn': 300,
      };
    }
    if (method == 'PUT' && normalized == '/me/avatar') {
      return {
        'avatarKey': 'pending/2026-07-27/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        'avatarUrl': 'https://example.invalid/avatar.jpg',
        'picture': 'https://example.invalid/avatar.jpg',
      };
    }
    if (method == 'DELETE' && normalized == '/me/avatar') {
      return null;
    }
    if (method == 'GET' && normalized == '/me') {
      return {
        'user': {
          'sub': 'preview-user',
          'email': 'preview@example.com',
          'displayName': _meDisplayName,
          'avatarKey': null,
          'avatarUrl': null,
          'picture': null,
          'destinationCity': _meDestinationCity,
          'interestedCategories': List<String>.from(_meInterests),
          'onboardingCompleted': _meOnboardingCompleted,
        },
        'memberships': const [],
      };
    }
    if (method == 'PATCH' && normalized == '/me') {
      final map = body is Map
          ? Map<String, dynamic>.from(body)
          : <String, dynamic>{};
      if (map['displayName'] != null) {
        _meDisplayName = map['displayName'].toString();
      }
      if (map['destinationCity'] != null) {
        _meDestinationCity = map['destinationCity'].toString();
      }
      if (map['interestedCategories'] is List) {
        _meInterests = (map['interestedCategories'] as List)
            .map((e) => e.toString())
            .toList();
      }
      if (map['onboardingCompleted'] == true) {
        _meOnboardingCompleted = true;
      }
      return {
        'id': 'preview-user',
        'email': 'preview@example.com',
        'displayName': _meDisplayName,
        'destinationCity': _meDestinationCity,
        'interestedCategories': List<String>.from(_meInterests),
        'onboardingCompleted': _meOnboardingCompleted,
        'avatarUrl': null,
      };
    }
    if (method == 'POST' && normalized.contains('/presign')) {
      return {
        'attachmentId': 'att-preview-1',
        'uploadUrl': 'https://example.invalid/upload',
      };
    }

    throw PlatformApiException(
      'PREVIEW_UNHANDLED',
      'Dev preview has no fixture for $method $normalized',
      404,
    );
  }

  String _soonSlotIso(int hour) {
    final day = DateTime.now().toUtc().add(const Duration(days: 2));
    return DateTime.utc(day.year, day.month, day.day, hour).toIso8601String();
  }
}
