import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class CognitoAuthService {
  CognitoAuthService._();
  static final instance = CognitoAuthService._();
  static const _appAuth = FlutterAppAuth();
  static const _storage = FlutterSecureStorage();
  static const _hostedUiDomain = String.fromEnvironment(
    'COGNITO_HOSTED_UI_DOMAIN',
  );
  static const _issuer = String.fromEnvironment('COGNITO_ISSUER');
  static const _clientId = String.fromEnvironment('COGNITO_MOBILE_CLIENT_ID');
  static const _redirect = 'ateno://auth/callback';
  static const _logoutRedirect = 'ateno://auth/logout';
  static const _socialProviders = String.fromEnvironment('SOCIAL_PROVIDERS');

  static bool supportsSocialProvider(String provider) => _socialProviders
      .split(',')
      .map((value) => value.trim().toLowerCase())
      .contains(provider.toLowerCase());

  Future<String?> accessToken() async {
    final expires = DateTime.tryParse(
      await _storage.read(key: 'expires_at') ?? '',
    );
    if (expires != null &&
        expires.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return _storage.read(key: 'access_token');
    }
    final refresh = await _storage.read(key: 'refresh_token');
    if (refresh == null || !_isConfigured) {
      return null;
    }
    final result = await _appAuth.token(
      TokenRequest(
        _clientId,
        _redirect,
        serviceConfiguration: _serviceConfiguration,
        refreshToken: refresh,
        scopes: const ['openid', 'email', 'profile'],
      ),
    );
    if (result.accessToken == null) {
      return null;
    }
    await _save(result);
    return result.accessToken;
  }

  Future<void> signIn() async {
    await _signIn();
  }

  Future<void> signInWithGoogle() => _signIn(identityProvider: 'Google');

  Future<void> signInWithApple() =>
      _signIn(identityProvider: 'SignInWithApple');

  Future<void> _signIn({String? identityProvider}) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_HOSTED_UI_DOMAIN, COGNITO_ISSUER and '
        'COGNITO_MOBILE_CLIENT_ID are required.',
      );
    }
    final result = await _appAuth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        _clientId,
        _redirect,
        serviceConfiguration: _serviceConfiguration,
        scopes: const ['openid', 'email', 'profile'],
        promptValues: const ['login'],
        additionalParameters: identityProvider == null
            ? null
            : <String, String>{'identity_provider': identityProvider},
      ),
    );
    if (result.accessToken == null) {
      throw StateError('Cognito sign-in did not return an access token.');
    }
    await _save(result);
  }

  Future<void> signOut() async {
    final idToken = await _storage.read(key: 'id_token');
    await _storage.deleteAll();
    if (_isConfigured && idToken != null) {
      await _appAuth.endSession(
        EndSessionRequest(
          idTokenHint: idToken,
          postLogoutRedirectUrl: _logoutRedirect,
          serviceConfiguration: _serviceConfiguration,
        ),
      );
    }
  }

  static bool get _isConfigured =>
      _hostedUiDomain.isNotEmpty && _issuer.isNotEmpty && _clientId.isNotEmpty;

  static AuthorizationServiceConfiguration get _serviceConfiguration {
    final hosted = _hostedUiDomain.replaceAll(RegExp(r'/+$'), '');
    return AuthorizationServiceConfiguration(
      authorizationEndpoint: '$hosted/oauth2/authorize',
      tokenEndpoint: '$hosted/oauth2/token',
      endSessionEndpoint: '$hosted/logout',
    );
  }

  Future<void> _save(TokenResponse result) async {
    await _storage.write(key: 'access_token', value: result.accessToken);
    if (result.idToken != null) {
      await _storage.write(key: 'id_token', value: result.idToken);
    }
    if (result.refreshToken != null) {
      await _storage.write(key: 'refresh_token', value: result.refreshToken);
    }
    final expiration =
        result.accessTokenExpirationDateTime ??
        DateTime.now().add(const Duration(minutes: 14));
    await _storage.write(
      key: 'expires_at',
      value: expiration.toIso8601String(),
    );
  }
}
