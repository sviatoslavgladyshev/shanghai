class ApiConfig {
  ApiConfig._();

  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get baseUrl {
    final trimmed = _rawBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) {
      throw StateError(
        'API_BASE_URL is required. Start Flutter with '
        '--dart-define-from-file=.env.json.',
      );
    }
    return trimmed;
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
