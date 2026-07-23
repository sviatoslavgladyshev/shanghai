class ApiConfig {
  ApiConfig._();

  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://us-central1-oyola-ai.cloudfunctions.net/api',
  );

  static String get baseUrl {
    final trimmed = _rawBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/api')) return trimmed;
    return '$trimmed/api';
  }

  static String endpoint(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$baseUrl$normalizedPath';
  }

  static bool isHttpUrl(String? value) {
    if (value == null) return false;
    final v = value.trim().toLowerCase();
    return v.startsWith('http://') || v.startsWith('https://');
  }
}
