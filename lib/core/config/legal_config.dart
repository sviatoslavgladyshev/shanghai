class LegalConfig {
  LegalConfig._();

  static const String _rawBaseUrl = String.fromEnvironment(
    'LEGAL_BASE_URL',
    defaultValue: 'https://ateno.co',
  );

  static String get baseUrl =>
      _rawBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  static String _path(String value) {
    final normalizedPath = value.startsWith('/') ? value : '/$value';
    return '$baseUrl$normalizedPath';
  }

  static String get privacyPolicyUrl => _path('/privacy');
  static String get termsOfUseUrl => _path('/terms');
  static String get termsOfServiceUrl => _path('/terms');
  static String get supportUrl => _path('/support');

  static const String supportEmail = 'info@ateno.co';
}
