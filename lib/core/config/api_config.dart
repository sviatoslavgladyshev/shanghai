import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConfig {
  ApiConfig._();

  static String get baseUrl {
    final trimmed = (dotenv.env['API_BASE_URL'] ?? '').trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );
    if (trimmed.isEmpty) {
      throw StateError('API_BASE_URL is required in the root .env file.');
    }
    return trimmed;
  }

  static String endpoint(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = baseUrl;

    if (normalizedPath == '/api/v1' || normalizedPath.startsWith('/api/v1/')) {
      if (base.endsWith('/api/v1')) {
        return '$base${normalizedPath.replaceFirst('/api/v1', '')}';
      }
      return '$base$normalizedPath';
    }

    if (base.endsWith('/api/v1')) {
      return '$base$normalizedPath';
    }
    if (base.endsWith('/api')) {
      return '$base/v1$normalizedPath';
    }
    return '$base/api/v1$normalizedPath';
  }

  static bool isHttpUrl(String? value) {
    if (value == null) return false;
    final v = value.trim().toLowerCase();
    return v.startsWith('http://') || v.startsWith('https://');
  }
}
