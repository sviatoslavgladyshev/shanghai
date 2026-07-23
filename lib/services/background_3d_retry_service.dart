import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Legacy persisted 3D retries are retired.
///
/// The app now triggers `/rooms/generate-space` directly from the results UI,
/// so it should not replay stale locally persisted 3D jobs from older builds.
/// This service only purges any previously stored retry payloads.
class Background3DRetryService {
  Background3DRetryService._();

  static const String _prefsKey = 'pending_3d_retry_jobs_v1';
  static bool _didPurge = false;

  static Future<void> start() => _purgeLegacyQueueOnce();

  static Future<void> scheduleRetry({
    required String imageSource,
    String? designId,
    String? reason,
  }) async {
    await _purgeLegacyQueueOnce();
    debugPrint(
      '[Background3DRetry] Ignoring legacy client-side 3D retry. '
      'Results-driven 3D generation is active.',
    );
  }

  static Future<void> processPendingJobs() => _purgeLegacyQueueOnce();

  static Future<void> _purgeLegacyQueueOnce() async {
    if (kIsWeb || _didPurge) return;
    _didPurge = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.trim().isEmpty) {
        await prefs.remove(_prefsKey);
        return;
      }

      final payloadPaths = <String>{};
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final path = map['payloadFilePath']?.toString().trim() ?? '';
          if (path.isNotEmpty) {
            payloadPaths.add(path);
          }
        }
      }

      for (final path in payloadPaths) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }

      await prefs.remove(_prefsKey);
      if (payloadPaths.isNotEmpty) {
        debugPrint(
          '[Background3DRetry] Purged ${payloadPaths.length} stale client-side '
          '3D job(s).',
        );
      }

      final dir = await getApplicationDocumentsDirectory();
      final queueDir = Directory('${dir.path}/pending_3d_jobs');
      if (await queueDir.exists()) {
        await queueDir.delete(recursive: true);
      }
    } catch (error) {
      debugPrint('[Background3DRetry] Failed to purge legacy queue: $error');
    }
  }
}
