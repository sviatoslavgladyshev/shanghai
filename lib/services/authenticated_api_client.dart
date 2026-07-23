import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, debugPrint;
import 'package:http/http.dart' as http;

import 'api_auth_headers.dart';
import 'api_exceptions.dart';
import 'firebase_auth_token_service.dart';
import 'moderation_guard_service.dart';

/// A backend response with its JSON payload already decoded (when the body
/// is a JSON object). Lets services branch on status codes without each one
/// re-implementing decode + moderation handling.
class JsonApiResponse {
  final int statusCode;
  final String body;
  final Map<String, dynamic>? json;

  const JsonApiResponse({
    required this.statusCode,
    required this.body,
    this.json,
  });

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// `true` when a 2xx payload still carries the backend's error envelope
  /// (`success: false` or `status: "error"`).
  bool get hasErrorEnvelope {
    final payload = json;
    if (payload == null) return false;
    return payload['success'] == false ||
        payload['status']?.toString() == 'error';
  }

  String? get envelopeErrorMessage {
    final payload = json;
    if (payload == null) return null;
    for (final value in [payload['message'], payload['error']]) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  String? get envelopeErrorCode {
    final payload = json;
    if (payload == null) return null;
    for (final value in [payload['code'], payload['error']]) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  /// Returns the decoded payload, throwing a typed [ApiException] for
  /// non-2xx statuses, non-JSON-object bodies, and error envelopes.
  Map<String, dynamic> envelopeOrThrow({
    String fallbackMessage = 'Request failed.',
  }) {
    if (!isSuccess) {
      throw ApiException(
        envelopeErrorMessage ?? 'HTTP $statusCode',
        statusCode: statusCode,
        code: envelopeErrorCode,
      );
    }
    final payload = json;
    if (payload == null) {
      throw ApiException(
        'Unexpected response format from server (expected JSON object).',
        statusCode: statusCode,
      );
    }
    if (hasErrorEnvelope) {
      throw ApiException(
        envelopeErrorMessage ?? fallbackMessage,
        statusCode: statusCode,
        code: envelopeErrorCode,
      );
    }
    return payload;
  }
}

class AuthenticatedApiClient {
  AuthenticatedApiClient._();

  static int _nextRequestId = 0;

  /// Applied to every request unless a call site passes its own [Duration].
  /// Long-running endpoints (e.g. generation) must pass an explicit timeout.
  static const Duration defaultTimeout = Duration(seconds: 20);

  /// Separate, more generous budget for acquiring the Firebase Auth ID token
  /// and App Check token before the HTTP request is even made. A cold App
  /// Check attestation refresh (e.g. right after the app resumes from a long
  /// background suspension) can legitimately take longer than
  /// [defaultTimeout] without anything actually being broken — cutting it off
  /// at the same short window used to just abort and retry the whole thing
  /// forever, never giving the attestation refresh a chance to finish.
  static const Duration _tokenAcquisitionTimeout = Duration(seconds: 45);

  static Future<http.Response> get(
    Uri uri, {
    User? user,
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    return _send(
      method: 'GET',
      uri: uri,
      user: user,
      extraHeaders: headers,
      timeout: timeout,
    );
  }

  static Future<http.Response> post(
    Uri uri, {
    User? user,
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) {
    return _send(
      method: 'POST',
      uri: uri,
      user: user,
      extraHeaders: headers,
      body: body,
      timeout: timeout,
    );
  }

  static Future<http.Response> patch(
    Uri uri, {
    User? user,
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
  }) {
    return _send(
      method: 'PATCH',
      uri: uri,
      user: user,
      extraHeaders: headers,
      body: body,
      timeout: timeout,
    );
  }

  static Future<http.Response> delete(
    Uri uri, {
    User? user,
    Map<String, String>? headers,
    Object? body,
    bool includeContentType = true,
    Duration? timeout,
  }) {
    return _send(
      method: 'DELETE',
      uri: uri,
      user: user,
      extraHeaders: headers,
      body: body,
      includeContentType: includeContentType,
      timeout: timeout,
    );
  }

  /// Sends a request and returns the response with its JSON payload decoded.
  ///
  /// Centralizes the moderation-ban check that every service used to
  /// duplicate: a banned-account error response throws
  /// [AccountBannedException] after reporting to [ModerationGuardService].
  /// Other non-2xx statuses are returned to the caller for branching.
  static Future<JsonApiResponse> requestJson({
    required String method,
    required Uri uri,
    User? user,
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
    String moderationSource = 'api',
  }) async {
    final response = await _send(
      method: method,
      uri: uri,
      user: user,
      extraHeaders: headers,
      body: body,
      timeout: timeout,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final blocked = await ModerationGuardService.handleHttpError(
        statusCode: response.statusCode,
        responseBody: response.body,
        source: moderationSource,
      );
      if (blocked) {
        throw const AccountBannedException('This account is banned.');
      }
    }

    Map<String, dynamic>? json;
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          json = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // Non-JSON body; callers observe json == null.
      }
    }

    return JsonApiResponse(
      statusCode: response.statusCode,
      body: response.body,
      json: json,
    );
  }

  static Future<http.Response> _send({
    required String method,
    required Uri uri,
    User? user,
    Map<String, String>? extraHeaders,
    Object? body,
    bool includeContentType = true,
    Duration? timeout,
  }) async {
    final requestId = ++_nextRequestId;
    final totalWatch = Stopwatch()..start();
    final resolvedUser = user ?? FirebaseAuth.instance.currentUser;
    if (resolvedUser == null) {
      _trace(requestId, 'start.no_user', method: method, uri: uri);
      throw StateError('No signed in user.');
    }
    final resolvedTimeout = timeout ?? defaultTimeout;
    _trace(
      requestId,
      'start',
      method: method,
      uri: uri,
      fields: {
        'timeoutMs': resolvedTimeout.inMilliseconds,
        'lifecycle': _lifecycleName,
        'hasBody': body != null,
      },
    );

    Future<Map<String, String>> buildHeaders(bool forceRefresh) async {
      final watch = Stopwatch()..start();
      _trace(
        requestId,
        'headers.start',
        method: method,
        uri: uri,
        fields: {'forceRefresh': forceRefresh},
      );
      final idToken = await FirebaseAuthTokenService.getIdToken(
        user: resolvedUser,
        forceRefresh: forceRefresh,
        logPrefix: '[ApiClient][$requestId]',
      );
      final headers = await ApiAuthHeaders.build(
        idToken: idToken,
        includeContentType: includeContentType,
        requestId: requestId,
      );
      if (extraHeaders != null && extraHeaders.isNotEmpty) {
        headers.addAll(extraHeaders);
      }
      _trace(
        requestId,
        'headers.ready',
        method: method,
        uri: uri,
        fields: {
          'elapsedMs': watch.elapsedMilliseconds,
          'hasAppCheck': headers.containsKey('X-Firebase-AppCheck'),
          'extraHeaders': extraHeaders?.keys.join(',') ?? '',
        },
      );
      return headers;
    }

    Future<http.Response> performWithTimeout(bool forceRefresh) async {
      final headersWatch = Stopwatch()..start();
      late final Map<String, String> headers;
      try {
        headers = await buildHeaders(forceRefresh).timeout(
          _tokenAcquisitionTimeout,
          onTimeout: () {
            _trace(
              requestId,
              'headers.timeout',
              method: method,
              uri: uri,
              fields: {
                'elapsedMs': headersWatch.elapsedMilliseconds,
                'timeoutMs': _tokenAcquisitionTimeout.inMilliseconds,
                'forceRefresh': forceRefresh,
              },
            );
            throw ApiTimeoutException(
              method: method,
              uri: uri,
              duration: _tokenAcquisitionTimeout,
            );
          },
        );
      } catch (error) {
        _trace(
          requestId,
          'headers.error',
          method: method,
          uri: uri,
          fields: {
            'elapsedMs': headersWatch.elapsedMilliseconds,
            'forceRefresh': forceRefresh,
            'error': _describeError(error),
          },
        );
        rethrow;
      }

      final Future<http.Response> request;
      switch (method) {
        case 'GET':
          request = http.get(uri, headers: headers);
          break;
        case 'POST':
          request = http.post(uri, headers: headers, body: body);
          break;
        case 'PATCH':
          request = http.patch(uri, headers: headers, body: body);
          break;
        case 'DELETE':
          request = http.delete(uri, headers: headers, body: body);
          break;
        default:
          throw UnsupportedError('Unsupported method: $method');
      }

      final requestWatch = Stopwatch()..start();
      _trace(
        requestId,
        'http.start',
        method: method,
        uri: uri,
        fields: {
          'forceRefresh': forceRefresh,
          'lifecycle': _lifecycleName,
          'hasAppCheck': headers.containsKey('X-Firebase-AppCheck'),
        },
      );
      try {
        final response = await request.timeout(
          resolvedTimeout,
          onTimeout: () {
            _trace(
              requestId,
              'http.timeout',
              method: method,
              uri: uri,
              fields: {
                'elapsedMs': requestWatch.elapsedMilliseconds,
                'timeoutMs': resolvedTimeout.inMilliseconds,
                'forceRefresh': forceRefresh,
                'lifecycle': _lifecycleName,
              },
            );
            throw ApiTimeoutException(
              method: method,
              uri: uri,
              duration: resolvedTimeout,
            );
          },
        );
        _trace(
          requestId,
          'http.response',
          method: method,
          uri: uri,
          fields: {
            'status': response.statusCode,
            'elapsedMs': requestWatch.elapsedMilliseconds,
            'totalMs': totalWatch.elapsedMilliseconds,
            'forceRefresh': forceRefresh,
          },
        );
        return response;
      } catch (error) {
        _trace(
          requestId,
          'http.error',
          method: method,
          uri: uri,
          fields: {
            'elapsedMs': requestWatch.elapsedMilliseconds,
            'totalMs': totalWatch.elapsedMilliseconds,
            'forceRefresh': forceRefresh,
            'lifecycle': _lifecycleName,
            'error': _describeError(error),
          },
        );
        rethrow;
      }
    }

    // The token-acquisition phase (Firebase Auth ID token + App Check) has
    // its own, more generous timeout above — this only bounds the actual
    // HTTP call to our backend.
    final initialResponse = await performWithTimeout(false);
    if (initialResponse.statusCode != 401) {
      _trace(
        requestId,
        'done',
        method: method,
        uri: uri,
        fields: {
          'status': initialResponse.statusCode,
          'totalMs': totalWatch.elapsedMilliseconds,
        },
      );
      return initialResponse;
    }

    _trace(
      requestId,
      'retry_401',
      method: method,
      uri: uri,
      fields: {'totalMs': totalWatch.elapsedMilliseconds},
    );
    final retryResponse = await performWithTimeout(true);
    _trace(
      requestId,
      'done',
      method: method,
      uri: uri,
      fields: {
        'status': retryResponse.statusCode,
        'totalMs': totalWatch.elapsedMilliseconds,
      },
    );
    return retryResponse;
  }

  static String get _lifecycleName =>
      WidgetsBinding.instance.lifecycleState?.name ?? 'unknown';

  static String _safeUri(Uri uri) {
    final path = uri.path.isEmpty ? '/' : uri.path;
    return '${uri.scheme}://${uri.host}$path';
  }

  static String _describeError(Object error) {
    final type = error.runtimeType.toString();
    final text = error.toString().replaceAll('\n', ' ');
    return text.length > 180
        ? '$type:${text.substring(0, 180)}...'
        : '$type:$text';
  }

  static void _trace(
    int requestId,
    String event, {
    required String method,
    required Uri uri,
    Map<String, Object?> fields = const {},
  }) {
    final payload = fields.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint(
      '[NetworkTrace] ${DateTime.now().toIso8601String()} '
      'request=net_$requestId event=$event method=$method url=${_safeUri(uri)} '
      '$payload',
    );
  }
}
