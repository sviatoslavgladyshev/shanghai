import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, kReleaseMode;
import 'package:flutter/widgets.dart' show debugPrint;

class FirebaseAppCheckService {
  FirebaseAppCheckService._();

  static Future<void>? _activationFuture;
  static bool _isActivated = false;
  static DateTime? _tokenRetryAfter;

  static const Duration defaultTokenAttemptTimeout = Duration(seconds: 5);
  static const Duration _debugTokenFailureCooldown = Duration(minutes: 5);
  static const Duration _tokenFailureCooldown = Duration(minutes: 1);

  static bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static bool get _useDebugProvider => !kReleaseMode;
  static bool get _enableDebugAppCheck =>
      const bool.fromEnvironment('ATENO_ENABLE_DEBUG_APP_CHECK');
  static bool get _shouldUseAppCheck => kReleaseMode || _enableDebugAppCheck;

  static Future<void> activate() {
    if (!_isSupportedPlatform || !_shouldUseAppCheck || _isActivated) {
      debugPrint(
        '[AppCheckTrace] ${DateTime.now().toIso8601String()} '
        'event=activate.skip supported=$_isSupportedPlatform '
        'enabled=$_shouldUseAppCheck activated=$_isActivated',
      );
      return Future.value();
    }

    final existing = _activationFuture;
    if (existing != null) {
      debugPrint(
        '[AppCheckTrace] ${DateTime.now().toIso8601String()} '
        'event=activate.join_existing',
      );
      return existing;
    }

    final activation = _activateInternal();
    _activationFuture = activation;
    return activation;
  }

  static Future<void> _activateInternal() async {
    final watch = Stopwatch()..start();
    _trace('activate.start');
    try {
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);

      if (defaultTargetPlatform == TargetPlatform.android) {
        await FirebaseAppCheck.instance.activate(
          androidProvider: _useDebugProvider
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
        );
        debugPrint(
          '[main] Firebase App Check activated on Android '
          '(${_useDebugProvider ? "debug" : "playIntegrity"}).',
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await FirebaseAppCheck.instance.activate(
          appleProvider: _useDebugProvider
              ? AppleProvider.debug
              : AppleProvider.appAttestWithDeviceCheckFallback,
        );
        debugPrint(
          '[main] Firebase App Check activated on iOS '
          '(${_useDebugProvider ? "debug" : "appAttest"}).',
        );
      }

      _isActivated = true;
      _trace(
        'activate.success',
        fields: {'elapsedMs': watch.elapsedMilliseconds},
      );

      unawaited(_warmToken());
    } catch (e, st) {
      _activationFuture = null;
      _trace(
        'activate.error',
        fields: {
          'elapsedMs': watch.elapsedMilliseconds,
          'error': _describeError(e),
        },
      );
      debugPrint('[main] Firebase App Check activation failed: $e');
      debugPrint('$st');
    }
  }

  static Future<void> _warmToken() async {
    _trace('warmup.start');
    final watch = Stopwatch()..start();
    final warmedToken = await _getTokenWithRetry(
      forceRefresh: true,
      maxAttempts: 1,
      ensureActivated: false,
      logPrefix: '[main]',
      attemptTimeout: defaultTokenAttemptTimeout,
    );
    if (warmedToken == null || warmedToken.isEmpty) {
      _trace('warmup.empty', fields: {'elapsedMs': watch.elapsedMilliseconds});
      debugPrint('[main] Firebase App Check token warmup returned empty.');
    } else {
      _trace(
        'warmup.success',
        fields: {'elapsedMs': watch.elapsedMilliseconds},
      );
    }
  }

  static Future<String?> getToken({
    bool forceRefresh = false,
    int maxAttempts = 3,
    Duration attemptTimeout = defaultTokenAttemptTimeout,
    String logPrefix = '[AppCheck]',
  }) {
    if (!_shouldUseAppCheck) {
      _trace('token.skip_disabled');
      return Future.value(null);
    }

    return _getTokenWithRetry(
      forceRefresh: forceRefresh,
      maxAttempts: maxAttempts,
      ensureActivated: true,
      attemptTimeout: attemptTimeout,
      logPrefix: logPrefix,
    );
  }

  static Future<String?> _getTokenWithRetry({
    required bool forceRefresh,
    required int maxAttempts,
    required bool ensureActivated,
    required Duration attemptTimeout,
    required String logPrefix,
  }) async {
    if (!_isSupportedPlatform || !_shouldUseAppCheck) {
      _trace(
        'token.skip',
        logPrefix: logPrefix,
        fields: {
          'supported': _isSupportedPlatform,
          'enabled': _shouldUseAppCheck,
        },
      );
      return null;
    }

    final totalWatch = Stopwatch()..start();
    _trace(
      'token.start',
      logPrefix: logPrefix,
      fields: {
        'forceRefresh': forceRefresh,
        'attempts': maxAttempts < 1 ? 1 : maxAttempts,
        'ensureActivated': ensureActivated,
        'timeoutMs': attemptTimeout.inMilliseconds,
      },
    );

    if (ensureActivated) {
      await activate();
    }

    if (_tokenRetryAfter != null) {
      final retryAfter = _tokenRetryAfter!;
      if (DateTime.now().isBefore(retryAfter)) {
        _trace(
          'token.skip_cooldown',
          logPrefix: logPrefix,
          fields: {
            'retryAfter': retryAfter.toIso8601String(),
            'totalMs': totalWatch.elapsedMilliseconds,
          },
        );
        debugPrint(
          '$logPrefix Skipping Firebase App Check token fetch; '
          'token failed recently.',
        );
        return null;
      }
      _tokenRetryAfter = null;
    }

    Object? lastError;
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;

    for (var attempt = 1; attempt <= attempts; attempt++) {
      final shouldForceRefresh = forceRefresh || attempt > 1;
      final attemptWatch = Stopwatch()..start();
      _trace(
        'token.attempt_start',
        logPrefix: logPrefix,
        fields: {
          'attempt': '$attempt/$attempts',
          'forceRefresh': shouldForceRefresh,
        },
      );

      try {
        final token = await FirebaseAppCheck.instance
            .getToken(shouldForceRefresh)
            .timeout(attemptTimeout);
        if (token != null && token.isNotEmpty) {
          _tokenRetryAfter = null;
          _trace(
            'token.success',
            logPrefix: logPrefix,
            fields: {
              'attempt': '$attempt/$attempts',
              'elapsedMs': attemptWatch.elapsedMilliseconds,
              'totalMs': totalWatch.elapsedMilliseconds,
            },
          );
          if (attempt > 1) {
            debugPrint(
              '$logPrefix Firebase App Check token fetched on attempt '
              '$attempt/$attempts.',
            );
          }
          return token;
        }

        debugPrint(
          '$logPrefix Firebase App Check token was empty on attempt '
          '$attempt/$attempts.',
        );
        _trace(
          'token.empty',
          logPrefix: logPrefix,
          fields: {
            'attempt': '$attempt/$attempts',
            'elapsedMs': attemptWatch.elapsedMilliseconds,
          },
        );
      } catch (e, st) {
        lastError = e;
        _trace(
          'token.error',
          logPrefix: logPrefix,
          fields: {
            'attempt': '$attempt/$attempts',
            'elapsedMs': attemptWatch.elapsedMilliseconds,
            'error': _describeError(e),
          },
        );
        debugPrint(
          '$logPrefix Firebase App Check token fetch failed on attempt '
          '$attempt/$attempts: $e',
        );
        if (!_useDebugProvider) {
          debugPrint('$st');
        }
      }

      if (attempt < attempts) {
        await Future.delayed(Duration(milliseconds: 300 * attempt));
      }
    }

    if (lastError != null) {
      final cooldown = _useDebugProvider
          ? _debugTokenFailureCooldown
          : _tokenFailureCooldown;
      _tokenRetryAfter = DateTime.now().add(cooldown);
      _trace(
        'token.exhausted',
        logPrefix: logPrefix,
        fields: {
          'attempts': attempts,
          'totalMs': totalWatch.elapsedMilliseconds,
          'cooldownMs': cooldown.inMilliseconds,
          'lastError': _describeError(lastError),
        },
      );
      debugPrint(
        '$logPrefix Proceeding without App Check token after '
        '$attempts attempts.',
      );
    }

    return null;
  }

  static void _trace(
    String event, {
    String logPrefix = '[AppCheckTrace]',
    Map<String, Object?> fields = const {},
  }) {
    final payload = fields.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint(
      '$logPrefix ${DateTime.now().toIso8601String()} event=$event $payload',
    );
  }

  static String _describeError(Object? error) {
    if (error == null) return 'null';
    final type = error.runtimeType.toString();
    final text = error.toString().replaceAll('\n', ' ');
    return text.length > 180
        ? '$type:${text.substring(0, 180)}...'
        : '$type:$text';
  }
}
