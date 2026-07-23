import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show VoidCallback, debugPrint;

class NativeDesignLaunch {
  final String action;
  final String? designId;

  const NativeDesignLaunch({required this.action, this.designId});
}

class NativeDesignLaunchService {
  NativeDesignLaunchService._();

  static const MethodChannel _channel = MethodChannel(
    'com.ateno/scan_live_activity',
  );

  /// Registers [onAvailable] to fire whenever native code captures a new
  /// launch (widget tap, notification tap, deep link) while this channel's
  /// handler is live — covering the one case the resume/cold-start polling
  /// in [takePendingLaunch] misses: the app is already in the foreground, so
  /// there is no lifecycle transition for Dart to react to. Safe to call
  /// more than once; only the latest registration is kept, matching this
  /// channel's single listener.
  static void setLaunchAvailableListener(VoidCallback onAvailable) {
    _channel.setMethodCallHandler((call) async {
      debugPrint(
        '[NativeDesignLaunchService] methodCall method=${call.method} args=${call.arguments}',
      );
      if (call.method == 'pendingDesignLaunchAvailable') {
        onAvailable();
      }
      return null;
    });
  }

  static Future<NativeDesignLaunch?> takePendingLaunch() async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    try {
      debugPrint('[NativeDesignLaunchService] takePendingLaunch: requesting');
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'takePendingDesignLaunch',
      );
      debugPrint('[NativeDesignLaunchService] takePendingLaunch: raw=$raw');
      if (raw == null) return null;
      final action = raw['action']?.toString().trim() ?? '';
      if (action.isEmpty) return null;
      final designId = raw['designId']?.toString().trim();
      final launch = NativeDesignLaunch(
        action: action,
        designId: designId == null || designId.isEmpty ? null : designId,
      );
      debugPrint(
        '[NativeDesignLaunchService] takePendingLaunch: parsed action=${launch.action} designId=${launch.designId}',
      );
      return launch;
    } catch (error) {
      debugPrint('[NativeDesignLaunchService] Launch read failed: $error');
      return null;
    }
  }
}
