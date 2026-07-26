import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/platform/platform_api.dart';

/// AWS-only notification client.
///
/// In-app delivery uses authenticated polling so customers see business replies
/// while the app is open. Native APNs/SNS can be layered later via device API.
class PushNotificationService {
  PushNotificationService._();
  static final instance = PushNotificationService._();
  final _api = PlatformApi();
  Timer? _poller;
  Timer? _presencePoller;
  int _lastUnreadCount = 0;
  final ValueNotifier<Map<String, dynamic>?> latestForeground =
      ValueNotifier<Map<String, dynamic>?>(null);
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  void Function(Map<String, dynamic> data)? onNotificationTap;
  void Function(Map<String, dynamic> notification)? onForegroundMessage;

  Future<void> initialize() async {
    _poller?.cancel();
    _presencePoller?.cancel();
    _poller = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
    _presencePoller = Timer.periodic(
      const Duration(seconds: 45),
      (_) => _heartbeat(),
    );
    unawaited(_poll());
    unawaited(_heartbeat());
  }

  Future<bool> requestPermission() async {
    await _poll();
    return true;
  }

  Future<void> registerCurrentToken() async {
    await _poll();
    await _heartbeat();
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

  Future<void> _heartbeat() async {
    try {
      await _api.post('/presence/heartbeat');
    } catch (_) {}
  }

  Future<void> _poll() async {
    try {
      final count = await _api.get('/notifications/unread-count');
      final unread = int.parse(count['count'].toString());
      unreadCount.value = unread;
      if (unread > _lastUnreadCount) {
        final notifications = await _api.get(
          '/notifications',
          query: {'unread': 'true', 'limit': '1'},
        );
        if (notifications is List && notifications.isNotEmpty) {
          final payload = Map<String, dynamic>.from(notifications.first);
          latestForeground.value = payload;
          onForegroundMessage?.call(payload);
        }
      }
      _lastUnreadCount = unread;
    } catch (_) {
      // Before Cognito sign-in there is intentionally nothing to poll.
    }
  }

  void clearToast() => latestForeground.value = null;

  void dispose() {
    _poller?.cancel();
    _presencePoller?.cancel();
  }
}
