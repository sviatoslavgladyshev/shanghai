import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

class NotificationPermissionService {
  NotificationPermissionService._();

  static const MethodChannel _channel = MethodChannel(
    'com.ateno/scan_live_activity',
  );
  static const String _requestedKey = 'notifications_permission_requested_v1';

  static Future<void> requestOnFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final alreadyRequested = prefs.getBool(_requestedKey) ?? false;
    if (alreadyRequested) return;

    // Persist first so we never spam the system prompt.
    await prefs.setBool(_requestedKey, true);

    if (!Platform.isIOS && !Platform.isAndroid) return;

    try {
      await _channel.invokeMethod<bool>('requestNotificationPermission');
    } catch (error) {
      debugPrint('[NotificationPermissionService] Request failed: $error');
    }
  }
}
