import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/platform/platform_api.dart';

/// AWS-only notification client.
///
/// In-app delivery uses authenticated polling, so it works on every supported
/// device without third-party identity or messaging SDKs. Native background delivery
/// can be added by registering an AWS SNS endpoint ARN through the device API.
class PushNotificationService {
  PushNotificationService._();
  static final instance = PushNotificationService._();
  final _api = PlatformApi();
  Timer? _poller;
  int _lastUnreadCount = 0;
  void Function(Map<String, dynamic> data)? onNotificationTap;
  void Function(Map<String, dynamic> notification)? onForegroundMessage;

  Future<void> initialize() async {
    _poller?.cancel();
    _poller = Timer.periodic(const Duration(seconds: 15), (_) => _poll());
    unawaited(_poll());
  }

  Future<bool> requestPermission() async {
    // In-app AWS notification polling does not require an OS permission.
    await _poll();
    return true;
  }

  Future<void> registerCurrentToken() async {
    // There is deliberately no third-party messaging token. SNS registration is
    // performed only when a native APNs/ADM integration supplies an endpoint.
    await _poll();
  }

  Future<void> registerSnsEndpoint({
    required String endpointArn,
    required String platform,
  }) async {
    await _api.post(
      '/devices/register',
      body: {
        'platform': platform,
        'token': endpointArn,
        'appVersion': '1.0.1',
        'locale': 'ru',
        'deviceName': defaultTargetPlatform.name,
      },
    );
  }

  Future<void> _poll() async {
    try {
      final count = await _api.get('/notifications/unread-count');
      final unread = int.parse(count['count'].toString());
      if (unread > _lastUnreadCount) {
        final notifications = await _api.get(
          '/notifications',
          query: {'unread': 'true', 'limit': '1'},
        );
        if (notifications is List && notifications.isNotEmpty) {
          onForegroundMessage?.call(
            Map<String, dynamic>.from(notifications.first),
          );
        }
      }
      _lastUnreadCount = unread;
    } catch (_) {
      // Before Cognito sign-in there is intentionally nothing to poll.
    }
  }

  void dispose() => _poller?.cancel();
}
