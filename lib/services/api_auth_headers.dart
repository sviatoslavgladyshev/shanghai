import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/widgets.dart' show debugPrint;

import 'firebase_app_check_service.dart';

class ApiAuthHeaders {
  ApiAuthHeaders._();

  static Future<Map<String, String>> build({
    required String idToken,
    bool includeContentType = true,
    int? requestId,
  }) async {
    final watch = Stopwatch()..start();
    final requestLabel = requestId == null ? 'none' : 'net_$requestId';
    debugPrint(
      '[NetworkTrace] ${DateTime.now().toIso8601String()} '
      'request=$requestLabel event=auth_headers.start '
      'includeContentType=$includeContentType',
    );
    final headers = <String, String>{'Authorization': 'Bearer $idToken'};

    if (includeContentType) {
      headers['Content-Type'] = 'application/json';
    }

    final appCheckToken = await FirebaseAppCheckService.getToken(
      logPrefix: '[ApiAuthHeaders]',
      maxAttempts: 1,
      attemptTimeout: FirebaseAppCheckService.defaultTokenAttemptTimeout,
    );
    if (appCheckToken != null && appCheckToken.isNotEmpty) {
      headers['X-Firebase-AppCheck'] = appCheckToken;
    } else if (!kIsWeb && kReleaseMode) {
      debugPrint('[ApiAuthHeaders] Building request without App Check token.');
    }
    debugPrint(
      '[NetworkTrace] ${DateTime.now().toIso8601String()} '
      'request=$requestLabel event=auth_headers.done '
      'elapsedMs=${watch.elapsedMilliseconds} '
      'hasAppCheck=${headers.containsKey('X-Firebase-AppCheck')}',
    );

    return headers;
  }
}
