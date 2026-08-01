import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/platform/platform_api.dart';

enum PushPermissionStatus { unknown, granted, denied }

/// AWS-only notification client.
///
/// System permission is requested through the existing native channel
/// (`com.ateno/scan_live_activity` → `requestNotificationPermission`).
/// In-app delivery still uses authenticated polling while the app is open.
class PushNotificationService {
  PushNotificationService._();
  static final instance = PushNotificationService._();
  static const _permissionKey = 'push_permission_status_v1';
  static const _channel = MethodChannel('com.ateno/scan_live_activity');

  final _api = PlatformApi();
  final _localNotifications = FlutterLocalNotificationsPlugin();
  Timer? _poller;
  Timer? _presencePoller;
  int _lastUnreadCount = 0;
  final ValueNotifier<Map<String, dynamic>?> latestForeground =
      ValueNotifier<Map<String, dynamic>?>(null);
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  final ValueNotifier<PushPermissionStatus> permissionStatus = ValueNotifier(
    PushPermissionStatus.unknown,
  );
  void Function(Map<String, dynamic> data)? onNotificationTap;
  void Function(Map<String, dynamic> notification)? onForegroundMessage;

  bool _permissionLoaded = false;
  bool _localNotificationsInitialized = false;

  Future<void> initialize() async {
    await loadPermissionStatus();
    await _initializeLocalNotifications();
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

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsInitialized || kIsWeb) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          onNotificationTap?.call(Map<String, dynamic>.from(jsonDecode(raw)));
        } catch (_) {
          // Ignore malformed local notification payloads.
        }
      },
    );
    _localNotificationsInitialized = true;
  }

  Future<void> loadPermissionStatus() async {
    if (_permissionLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_permissionKey);
    permissionStatus.value = switch (raw) {
      'granted' => PushPermissionStatus.granted,
      'denied' => PushPermissionStatus.denied,
      _ => PushPermissionStatus.unknown,
    };
    _permissionLoaded = true;
  }

  Future<void> _persistPermission(PushPermissionStatus status) async {
    permissionStatus.value = status;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_permissionKey, switch (status) {
      PushPermissionStatus.granted => 'granted',
      PushPermissionStatus.denied => 'denied',
      PushPermissionStatus.unknown => 'unknown',
    });
  }

  String statusLabelRu(PushPermissionStatus status) {
    return switch (status) {
      PushPermissionStatus.granted => 'Разрешены',
      PushPermissionStatus.denied => 'Запрещены',
      PushPermissionStatus.unknown => 'Не настроены',
    };
  }

  /// Shows the OS notification permission dialog when possible.
  ///
  /// Returns `true` when notifications are allowed. If the user previously
  /// denied the prompt permanently, returns `false` without showing a dialog —
  /// call [openSystemSettings] so they can enable it manually.
  Future<bool> requestPermission() async {
    if (kIsWeb) {
      await _persistPermission(PushPermissionStatus.granted);
      return true;
    }

    if (!Platform.isIOS && !Platform.isAndroid) {
      await _persistPermission(PushPermissionStatus.granted);
      return true;
    }

    try {
      final granted =
          await _channel.invokeMethod<bool>('requestNotificationPermission') ??
          false;
      await _persistPermission(
        granted ? PushPermissionStatus.granted : PushPermissionStatus.denied,
      );
      if (granted) {
        unawaited(registerCurrentToken());
      }
      return granted;
    } catch (error) {
      debugPrint('[PushNotificationService] Permission request failed: $error');
      await _persistPermission(PushPermissionStatus.denied);
      return false;
    }
  }

  Future<void> markPermissionDenied() async {
    await _persistPermission(PushPermissionStatus.denied);
  }

  Future<bool> openSystemSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (error) {
      debugPrint('[PushNotificationService] openAppSettings failed: $error');
      return false;
    }
  }

  Future<void> registerCurrentToken() async {
    // Delivery is local: this refreshes the authenticated polling state.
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
        'appVersion': '1.0.2',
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
          await _showLocalNotification(payload);
        }
      }
      _lastUnreadCount = unread;
    } catch (_) {
      // Before Cognito sign-in there is intentionally nothing to poll.
    }
  }

  Future<void> _showLocalNotification(Map<String, dynamic> payload) async {
    if (kIsWeb || permissionStatus.value != PushPermissionStatus.granted) {
      return;
    }
    await _initializeLocalNotifications();
    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title: (payload['title'] ?? 'Ateno').toString(),
      body: (payload['body'] ?? '').toString(),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'messages',
          'Messages',
          channelDescription: 'Новые сообщения и уведомления',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true),
      ),
      payload: jsonEncode(payload),
    );
  }

  void clearToast() => latestForeground.value = null;

  void dispose() {
    _poller?.cancel();
    _presencePoller?.cancel();
  }
}
