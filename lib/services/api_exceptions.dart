import 'dart:async';

/// Typed error for backend API failures.
///
/// Historically defined in `room_service.dart`; it lives here so the shared
/// HTTP client can throw it too. `room_service.dart` re-exports this file, so
/// existing `import 'room_service.dart'` call sites keep resolving these.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  const ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class AuthenticationException extends ApiException {
  const AuthenticationException(super.message, {super.statusCode = 401});
}

/// Thrown when an HTTP request exceeds its timeout budget.
///
/// Implements [TimeoutException] so existing `error is TimeoutException`
/// checks (e.g. `RoomService.isTransientNetworkError`) treat it as a
/// transient failure, and the message contains "timed out" so string-based
/// detectors (`DesignService.isTransientNetworkError`) match it as well.
class ApiTimeoutException extends ApiException implements TimeoutException {
  @override
  final Duration? duration;

  ApiTimeoutException({required String method, required Uri uri, this.duration})
    : super(
        'Request timed out after ${duration?.inSeconds ?? '?'}s: $method $uri',
        statusCode: 408,
        code: 'REQUEST_TIMEOUT',
      );
}
