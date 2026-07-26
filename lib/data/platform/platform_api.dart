import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/auth/cognito_auth_service.dart';
import '../../core/config/api_config.dart';

class PlatformApiException implements Exception {
  final String code;
  final String message;
  final int status;
  const PlatformApiException(this.code, this.message, this.status);
  @override
  String toString() => message;
}

class PlatformApi {
  PlatformApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, {Object? body, String? idempotencyKey}) =>
      _send('POST', path, body: body, idempotencyKey: idempotencyKey);
  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);
  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);
  Future<dynamic> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  /// Binary download (Apple Wallet .pkpass, etc.).
  Future<List<int>> getBytes(String path) async {
    final token = await CognitoAuthService.instance.accessToken();
    if (token == null) {
      throw const PlatformApiException(
        'AUTH_REQUIRED',
        'Войдите в аккаунт Cognito.',
        401,
      );
    }
    final uri = Uri.parse(ApiConfig.endpoint(path));
    final response = await _client.get(
      uri,
      headers: {
        'authorization': 'Bearer $token',
        'accept': '*/*',
        'accept-language': 'ru',
      },
    );
    if (response.statusCode >= 400) {
      Map<String, dynamic>? error;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          error = decoded['error'] is Map
              ? Map<String, dynamic>.from(decoded['error'] as Map)
              : null;
        }
      } catch (_) {
        error = null;
      }
      throw PlatformApiException(
        error?['code']?.toString() ?? 'HTTP_${response.statusCode}',
        error?['message']?.toString() ?? 'Не удалось скачать файл.',
        response.statusCode,
      );
    }
    return response.bodyBytes;
  }

  /// Public endpoints (published catalogs, etc.) — auth optional.
  Future<dynamic> getPublic(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query, requireAuth: false);

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    String? idempotencyKey,
    bool requireAuth = true,
  }) async {
    final token = await CognitoAuthService.instance.accessToken();
    if (requireAuth && token == null) {
      throw const PlatformApiException(
        'AUTH_REQUIRED',
        'Войдите в аккаунт Cognito.',
        401,
      );
    }
    final base = Uri.parse(ApiConfig.endpoint(path));
    final uri = query == null ? base : base.replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..headers['content-type'] = 'application/json'
      ..headers['accept-language'] = 'ru';
    if (token != null) {
      request.headers['authorization'] = 'Bearer $token';
    }
    if (idempotencyKey != null) {
      request.headers['idempotency-key'] = idempotencyKey;
    }
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] as Map? : null;
      throw PlatformApiException(
        error?['code']?.toString() ?? 'HTTP_${response.statusCode}',
        error?['message']?.toString() ?? 'Не удалось выполнить запрос.',
        response.statusCode,
      );
    }
    return decoded is Map ? decoded['data'] : decoded;
  }
}
