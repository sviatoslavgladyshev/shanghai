import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:mvp/core/config/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

enum StartupAuthState { checking, authenticated, unauthenticated, error }

enum CognitoSocialProvider { google, apple }

class CognitoUserProfile {
  final String? username;
  final String? sub;
  final String? email;
  final String? name;
  final String? picture;

  const CognitoUserProfile({
    this.username,
    this.sub,
    this.email,
    this.name,
    this.picture,
  });

  factory CognitoUserProfile.fromMap(Map<String, dynamic> map) {
    String? clean(Object? value) {
      final text = value?.toString().trim();
      if (text == null || text.isEmpty) return null;
      return text;
    }

    return CognitoUserProfile(
      username: clean(map['username']),
      sub: clean(map['sub']),
      email: clean(map['email']),
      name: clean(map['name']),
      picture: clean(map['picture']),
    );
  }

  Map<String, dynamic> toMap() => {
    if (username != null) 'username': username,
    if (sub != null) 'sub': sub,
    if (email != null) 'email': email,
    if (name != null) 'name': name,
    if (picture != null) 'picture': picture,
  };

  String get displayName => name ?? email ?? username ?? 'Путешественник';

  String get initials {
    final rawName = name?.trim();
    final source = (rawName != null && rawName.isNotEmpty)
        ? rawName
        : _localPart(email) ?? _localPart(username);
    if (source == null || source.isEmpty) return '';

    final parts = source
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return '';

    String firstGrapheme(String value) {
      final iterator = value.runes.iterator;
      if (!iterator.moveNext()) return '';
      return String.fromCharCode(iterator.current).toUpperCase();
    }

    if (parts.length == 1) {
      return firstGrapheme(parts.first);
    }
    final a = firstGrapheme(parts[0]);
    final b = firstGrapheme(parts[1]);
    if (a.isEmpty) return b;
    if (b.isEmpty) return a;
    return '$a$b';
  }

  static String? _localPart(String? value) {
    final cleaned = value?.trim();
    if (cleaned == null || cleaned.isEmpty) return null;
    final at = cleaned.indexOf('@');
    if (at <= 0) return cleaned;
    return cleaned.substring(0, at);
  }
}

class CognitoAuthException implements Exception {
  const CognitoAuthException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class CognitoAuthService {
  CognitoAuthService._();
  static final instance = CognitoAuthService._();
  static const _storage = FlutterSecureStorage();
  static const _guestModeEnabledKey = 'guest_mode_enabled_v1';
  static const _cachedProfileNameKey = 'cached_profile_name_v1';
  static const _cachedProfileEmailKey = 'cached_profile_email_v1';
  static const _cachedProfileUsernameKey = 'cached_profile_username_v1';
  static const _cachedProfileSubKey = 'cached_profile_sub_v1';
  static const _cachedProfilePictureKey = 'cached_profile_picture_v1';
  static const _cachedProfileAuthMethodKey = 'cached_profile_auth_method_v1';

  final ValueNotifier<StartupAuthState> authState = ValueNotifier(
    StartupAuthState.checking,
  );
  final ValueNotifier<bool> guestModeListenable = ValueNotifier(false);
  final ValueNotifier<CognitoUserProfile?> cachedUserProfile = ValueNotifier(
    null,
  );
  final ValueNotifier<String?> cachedAuthMethod = ValueNotifier(null);
  Future<void>? _checkInFlight;
  GoogleSignIn? _googleSignIn;

  bool get isGuestSession =>
      guestModeListenable.value &&
      authState.value == StartupAuthState.authenticated;

  static String get _issuer => (dotenv.env['COGNITO_ISSUER'] ?? '').trim();
  static String get _clientId =>
      (dotenv.env['COGNITO_MOBILE_CLIENT_ID'] ?? '').trim();
  static String get _googleServerClientId =>
      (dotenv.env['GOOGLE_SERVER_CLIENT_ID'] ?? '').trim();

  /// Cognito IdP names enabled for the mobile client.
  /// Example `.env`: `SOCIAL_PROVIDERS=Google,SignInWithApple`
  static Set<String> get configuredSocialProviders {
    final raw = (dotenv.env['SOCIAL_PROVIDERS'] ?? '').trim();
    if (raw.isEmpty) {
      return const {'Google', 'SignInWithApple'};
    }
    return raw
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
  }

  static bool get isGoogleSignInAvailable =>
      configuredSocialProviders.contains('Google');

  static bool get isAppleSignInAvailable =>
      configuredSocialProviders.contains('SignInWithApple') ||
      configuredSocialProviders.contains('Apple');

  String get _region {
    final issuerUri = Uri.tryParse(_issuer);
    final hostParts = issuerUri?.host.split('.') ?? const <String>[];
    if (hostParts.length >= 2 && hostParts.first == 'cognito-idp') {
      return hostParts[1];
    }
    throw const CognitoAuthException(
      'COGNITO_CONFIG_INVALID',
      'Sign-in is misconfigured. Please contact support.',
    );
  }

  Uri get _cognitoEndpoint =>
      Uri.parse('https://cognito-idp.$_region.amazonaws.com/');

  void _log(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  /// Never include tokens, secrets, or infra jargon in user-visible error text.
  static String _safeErrorMessage(Object error) {
    final raw = error is CognitoAuthException
        ? error.message
        : error.toString();
    final cleaned = raw
        .replaceAll(
          RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
          '[redacted-jwt]',
        )
        .replaceAll(RegExp(r'GOCSPX-[A-Za-z0-9_-]+'), '[redacted]')
        .trim();
    if (RegExp(
      r'cognito|amazon\s+ses|\baws\b|hosted ui',
      caseSensitive: false,
    ).hasMatch(cleaned)) {
      return 'Something went wrong. Please try again.';
    }
    return cleaned;
  }

  void _setState(StartupAuthState state, {String? reason}) {
    if (authState.value != state) {
      authState.value = state;
      if (state == StartupAuthState.unauthenticated && reason != null) {
        _log('AuthGate: unauthenticated ($reason)');
      }
    }
  }

  Future<void> checkStoredSession() {
    final running = _checkInFlight;
    if (running != null) {
      return running;
    }
    final next = _checkStoredSessionInternal();
    _checkInFlight = next;
    return next.whenComplete(() => _checkInFlight = null);
  }

  Future<void> _checkStoredSessionInternal() async {
    _setState(StartupAuthState.checking);
    _log('AuthGate: checking stored session');
    await hydrateCachedUserProfile();

    try {
      await _restoreGuestModeFlag();

      final storedAccess = await _storage.read(key: 'access_token');
      final refresh = await _storage.read(key: 'refresh_token');
      final expiresRaw = await _storage.read(key: 'expires_at');

      final hasAccess = storedAccess != null && storedAccess.isNotEmpty;
      final hasRefresh = refresh != null && refresh.isNotEmpty;

      if (!hasAccess && !hasRefresh) {
        if (guestModeListenable.value) {
          _log('AuthGate: continuing as guest');
          _setState(StartupAuthState.authenticated);
          return;
        }
        _log('AuthGate: no stored token');
        _setState(StartupAuthState.unauthenticated, reason: 'no stored token');
        return;
      }

      String? accessToValidate = hasAccess ? storedAccess : null;

      final expiresAt = DateTime.tryParse(expiresRaw ?? '');
      final accessLooksFresh =
          hasAccess &&
          expiresAt != null &&
          expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 1)));

      if (!accessLooksFresh && hasRefresh) {
        _log('AuthGate: attempting token refresh');
        accessToValidate = await _refreshAccessToken(refresh);
        if (accessToValidate == null || accessToValidate.isEmpty) {
          _log('AuthGate: refresh failed, clearing session');
          await clearStoredSession();
          _setState(StartupAuthState.unauthenticated, reason: 'refresh failed');
          return;
        }
      }

      if (accessToValidate == null || accessToValidate.isEmpty) {
        _log('AuthGate: no stored token');
        _setState(
          StartupAuthState.unauthenticated,
          reason: 'empty access token',
        );
        return;
      }

      final profile = await _verifyAccessTokenWithCognitoGetUser(
        accessToValidate,
      );
      if (profile == null) {
        _log('AuthGate: refresh failed, clearing session');
        await clearStoredSession();
        _setState(StartupAuthState.unauthenticated, reason: 'GetUser failed');
        return;
      }

      _log('AuthGate: access token valid');
      await _exitGuestMode();
      _setState(StartupAuthState.authenticated);
      _log('AuthGate: authenticated');
    } catch (_) {
      await clearStoredSession();
      _setState(StartupAuthState.error);
    }
  }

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

    final token = await _refreshAccessToken(refresh);
    if (token == null || token.isEmpty) {
      return null;
    }
    return token;
  }

  Future<bool> signInWithGoogle() =>
      signInWithSocialProvider(CognitoSocialProvider.google);

  Future<bool> signInWithApple() =>
      signInWithSocialProvider(CognitoSocialProvider.apple);

  /// Native Google / Apple sign-in, then exchange IdP token for Cognito JWTs.
  /// Returns `false` when the user cancels; throws on configuration or auth failures.
  Future<bool> signInWithSocialProvider(CognitoSocialProvider provider) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    if (provider == CognitoSocialProvider.google && !isGoogleSignInAvailable) {
      throw const CognitoAuthException(
        'SOCIAL_PROVIDER_DISABLED',
        'Google sign-in is not enabled for this build.',
      );
    }
    if (provider == CognitoSocialProvider.apple && !isAppleSignInAvailable) {
      throw const CognitoAuthException(
        'SOCIAL_PROVIDER_DISABLED',
        'Apple sign-in is not enabled for this build.',
      );
    }

    try {
      _log('AuthGate: starting social sign-in ($provider)');
      if (provider == CognitoSocialProvider.google) {
        _log(
          'AuthGate: Google serverClientId configured='
          '${_googleServerClientId.isNotEmpty}',
        );
      }
      final native = switch (provider) {
        CognitoSocialProvider.google => await _nativeGoogleSignIn(),
        CognitoSocialProvider.apple => await _nativeAppleSignIn(),
      };
      if (native == null) {
        _log('AuthGate: social sign-in cancelled ($provider)');
        return false;
      }
      _log('AuthGate: native $provider credential received; exchanging');

      final tokens = await _exchangeSocialIdToken(
        provider: provider,
        idToken: native.idToken,
        fullName: native.fullName,
      );

      await _saveFromAuthResult({
        'AccessToken': tokens.accessToken,
        'IdToken': tokens.idToken,
        'RefreshToken': tokens.refreshToken,
        'ExpiresIn': tokens.expiresIn,
      });

      final profile = await _verifyAccessTokenWithCognitoGetUser(
        tokens.accessToken,
      );
      if (profile == null) {
        await clearStoredSession();
        _setState(
          StartupAuthState.unauthenticated,
          reason: 'social GetUser failed',
        );
        throw const CognitoAuthException(
          'SESSION_VALIDATION_FAILED',
          'Session validation failed after social sign-in. Please try again.',
        );
      }

      await _exitGuestMode();
      _setState(StartupAuthState.authenticated);
      await _cacheAuthMethod(
        provider == CognitoSocialProvider.google ? 'google' : 'apple',
      );
      _log('AuthGate: authenticated via $provider');
      return true;
    } on CognitoAuthException catch (error) {
      _log('AuthGate: social sign-in failed ($provider): ${error.code}');
      if (provider == CognitoSocialProvider.google) {
        await clearGoogleSession();
      }
      rethrow;
    } catch (error) {
      _log(
        'AuthGate: social sign-in failed ($provider): '
        '${error.runtimeType}: ${_safeErrorMessage(error)}',
      );
      if (provider == CognitoSocialProvider.google) {
        await clearGoogleSession();
      }
      throw CognitoAuthException(
        'SOCIAL_SIGN_IN_FAILED',
        _safeErrorMessage(error),
      );
    }
  }

  /// Clears the native Google session so the next attempt can pick another account.
  Future<void> clearGoogleSession() async {
    final google = _googleSignIn;
    if (google == null) return;
    try {
      await google.signOut();
    } catch (error) {
      _log('AuthGate: Google signOut failed: ${_safeErrorMessage(error)}');
    }
    try {
      await google.disconnect();
    } catch (error) {
      _log('AuthGate: Google disconnect failed: ${_safeErrorMessage(error)}');
    }
  }

  Future<_NativeSocialCredential?> _nativeGoogleSignIn() async {
    final google = _googleSignIn ??= GoogleSignIn(
      scopes: const ['email', 'openid', 'profile'],
      serverClientId: _googleServerClientId.isEmpty
          ? null
          : _googleServerClientId,
    );
    try {
      // Prefer an explicit account picker when a previous attempt left a session.
      final account = await google.signIn();
      if (account == null) return null;
      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        await clearGoogleSession();
        throw const CognitoAuthException(
          'AUTH_FLOW_NOT_COMPLETED',
          'Google sign-in did not return an identity token. '
              'Confirm GOOGLE_SERVER_CLIENT_ID is the web OAuth client ID.',
        );
      }
      return _NativeSocialCredential(
        idToken: idToken,
        fullName: account.displayName,
      );
    } on CognitoAuthException {
      rethrow;
    } catch (error) {
      await clearGoogleSession();
      throw CognitoAuthException(
        'GOOGLE_NATIVE_FAILED',
        _safeErrorMessage(error),
      );
    }
  }

  Future<_NativeSocialCredential?> _nativeAppleSignIn() async {
    final applePlatform =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (!applePlatform || !await SignInWithApple.isAvailable()) {
      throw const CognitoAuthException(
        'SOCIAL_PROVIDER_DISABLED',
        'Sign in with Apple is not available on this device.',
      );
    }

    try {
      _log('AuthGate: requesting Apple identity credential');
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      final idToken = credential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw const CognitoAuthException(
          'AUTH_FLOW_NOT_COMPLETED',
          'Apple sign-in did not return an identity token.',
        );
      }
      final parts = [credential.givenName, credential.familyName]
          .whereType<String>()
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty);
      final fullName = parts.isEmpty ? null : parts.join(' ');
      _log(
        'AuthGate: Apple credential received '
        '(email=${credential.email != null}, name=${fullName != null})',
      );
      return _NativeSocialCredential(idToken: idToken, fullName: fullName);
    } on SignInWithAppleAuthorizationException catch (error) {
      _log(
        'AuthGate: Apple authorization error '
        'code=${error.code.name} message=${error.message}',
      );
      // Only an explicit cancel is treated as user dismissal.
      if (error.code == AuthorizationErrorCode.canceled) {
        return null;
      }
      if (error.code == AuthorizationErrorCode.unknown) {
        throw CognitoAuthException(
          'APPLE_NATIVE_FAILED',
          'Apple sign-in failed on this device. '
              'On Simulator, sign into an Apple ID in Settings, '
              'or test on a real iPhone.',
        );
      }
      throw CognitoAuthException(error.code.name, error.message);
    } on CognitoAuthException {
      rethrow;
    } catch (error) {
      throw CognitoAuthException(
        'APPLE_NATIVE_FAILED',
        _safeErrorMessage(error),
      );
    }
  }

  Future<_SocialExchangeTokens> _exchangeSocialIdToken({
    required CognitoSocialProvider provider,
    required String idToken,
    String? fullName,
  }) async {
    final uri = Uri.parse(ApiConfig.endpoint('/auth/social'));
    final body = <String, dynamic>{
      'provider': provider == CognitoSocialProvider.google ? 'google' : 'apple',
      'idToken': idToken,
      'clientId': _clientId,
    };
    final cleanedName = (fullName ?? '').trim();
    if (cleanedName.isNotEmpty) {
      body['fullName'] = cleanedName;
    }

    final response = await http.post(
      uri,
      headers: const {'content-type': 'application/json'},
      body: jsonEncode(body),
    );
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : (jsonDecode(response.body) as Map<String, dynamic>);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'];
      final errorMap = error is Map<String, dynamic> ? error : null;
      final code =
          errorMap?['code']?.toString() ??
          decoded['code']?.toString() ??
          'SOCIAL_EXCHANGE_FAILED';
      final message =
          errorMap?['message']?.toString() ??
          decoded['message']?.toString() ??
          'Social sign-in exchange failed (${response.statusCode}).';
      throw CognitoAuthException(code, message);
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Social sign-in exchange returned an unexpected payload.',
      );
    }
    final accessToken = data['accessToken']?.toString() ?? '';
    final exchangedIdToken = data['idToken']?.toString() ?? '';
    if (accessToken.isEmpty || exchangedIdToken.isEmpty) {
      throw const CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Social sign-in exchange did not return session tokens.',
      );
    }
    return _SocialExchangeTokens(
      accessToken: accessToken,
      idToken: exchangedIdToken,
      refreshToken: data['refreshToken']?.toString(),
      expiresIn: int.tryParse('${data['expiresIn'] ?? ''}') ?? 900,
    );
  }

  Future<void> continueAsGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestModeEnabledKey, true);
    guestModeListenable.value = true;
    _setState(StartupAuthState.authenticated);
    _log('AuthGate: authenticated as guest');
  }

  Future<void> exitGuestMode() async {
    await _exitGuestMode();
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      _setState(
        StartupAuthState.unauthenticated,
        reason: 'exitGuestMode without token',
      );
    }
  }

  Future<void> signInWithEmailPassword(String email, String password) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email and password are required.',
      );
    }

    final response = await _callCognitoIdp('InitiateAuth', {
      'AuthFlow': 'USER_PASSWORD_AUTH',
      'ClientId': _clientId,
      'AuthParameters': {'USERNAME': normalizedEmail, 'PASSWORD': password},
    });

    final authResult = response['AuthenticationResult'];
    if (authResult is! Map<String, dynamic>) {
      throw const CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Sign-in did not complete. Please try again.',
      );
    }

    await _saveFromAuthResult(authResult);
    await _cacheAuthMethod('email');
    final token = authResult['AccessToken']?.toString() ?? '';
    if (token.isEmpty) {
      throw const CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Sign-in did not return a session token.',
      );
    }

    final profile = await _verifyAccessTokenWithCognitoGetUser(token);
    if (profile == null) {
      await clearStoredSession();
      _setState(
        StartupAuthState.unauthenticated,
        reason: 'email GetUser failed',
      );
      throw const CognitoAuthException(
        'SESSION_VALIDATION_FAILED',
        'Session validation failed after sign-in. Please try again.',
      );
    }

    await _exitGuestMode();
    _setState(StartupAuthState.authenticated);
    _log('AuthGate: authenticated');
  }

  Future<bool> signUpWithEmailPassword({
    required String email,
    required String password,
    String? name,
  }) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email and password are required.',
      );
    }

    final attributes = <Map<String, String>>[
      {'Name': 'email', 'Value': normalizedEmail},
    ];
    final cleanedName = (name ?? '').trim();
    if (cleanedName.isNotEmpty) {
      attributes.add({'Name': 'name', 'Value': cleanedName});
    }

    final response = await _callCognitoIdp('SignUp', {
      'ClientId': _clientId,
      'Username': normalizedEmail,
      'Password': password,
      'UserAttributes': attributes,
    });

    return response['UserConfirmed'] == true;
  }

  Future<void> confirmSignUpCode({
    required String email,
    required String confirmationCode,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || confirmationCode.trim().isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email and confirmation code are required.',
      );
    }

    await _callCognitoIdp('ConfirmSignUp', {
      'ClientId': _clientId,
      'Username': normalizedEmail,
      'ConfirmationCode': confirmationCode.trim(),
    });
  }

  Future<void> resendSignUpCode({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email is required.',
      );
    }

    await _callCognitoIdp('ResendConfirmationCode', {
      'ClientId': _clientId,
      'Username': normalizedEmail,
    });
  }

  Future<void> forgotPassword({required String email}) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email is required.',
      );
    }

    await _callCognitoIdp('ForgotPassword', {
      'ClientId': _clientId,
      'Username': normalizedEmail,
    });
  }

  Future<void> confirmForgotPassword({
    required String email,
    required String confirmationCode,
    required String newPassword,
  }) async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty ||
        confirmationCode.trim().isEmpty ||
        newPassword.isEmpty) {
      throw const CognitoAuthException(
        'VALIDATION_ERROR',
        'Email, confirmation code, and new password are required.',
      );
    }

    await _callCognitoIdp('ConfirmForgotPassword', {
      'ClientId': _clientId,
      'Username': normalizedEmail,
      'ConfirmationCode': confirmationCode.trim(),
      'Password': newPassword,
    });
  }

  Future<void> signOut() async {
    await clearStoredSession();
    await _exitGuestMode();
    _setState(StartupAuthState.unauthenticated, reason: 'signOut');
  }

  /// Permanently deletes the Cognito user for the current access token.
  Future<void> deleteAccount() async {
    if (isGuestSession) {
      throw const CognitoAuthException(
        'GUEST_SESSION',
        'Guest sessions do not have an account to delete.',
      );
    }

    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const CognitoAuthException(
        'AUTH_REQUIRED',
        'Sign in again before deleting your account.',
      );
    }

    await _callCognitoIdp('DeleteUser', {'AccessToken': token});
    await clearStoredSession();
    await _exitGuestMode();
    _setState(StartupAuthState.unauthenticated, reason: 'account deleted');
    _log('AuthGate: account deleted');
  }

  Future<void> _restoreGuestModeFlag() async {
    final prefs = await SharedPreferences.getInstance();
    guestModeListenable.value = prefs.getBool(_guestModeEnabledKey) ?? false;
  }

  Future<void> _exitGuestMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestModeEnabledKey, false);
    if (guestModeListenable.value) {
      guestModeListenable.value = false;
    }
  }

  Future<void> clearStoredSession() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
    await _storage.delete(key: 'id_token');
    await _storage.delete(key: 'expires_at');
    await _clearCachedUserProfile();
  }

  Future<void> hydrateCachedUserProfile() async {
    if (cachedUserProfile.value != null) return;
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_cachedProfileEmailKey);
    final name = prefs.getString(_cachedProfileNameKey);
    final username = prefs.getString(_cachedProfileUsernameKey);
    final sub = prefs.getString(_cachedProfileSubKey);
    final picture = prefs.getString(_cachedProfilePictureKey);
    cachedAuthMethod.value = prefs.getString(_cachedProfileAuthMethodKey);
    if (email == null &&
        name == null &&
        username == null &&
        sub == null &&
        picture == null) {
      return;
    }
    cachedUserProfile.value = CognitoUserProfile(
      email: email,
      name: name,
      username: username,
      sub: sub,
      picture: picture,
    );
  }

  Future<void> _cacheAuthMethod(String method) async {
    cachedAuthMethod.value = method;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedProfileAuthMethodKey, method);
  }

  /// Updates the cached profile photo URL (or clears it when [picture] is null).
  Future<void> updateCachedPicture(String? picture) async {
    final current = cachedUserProfile.value;
    final next = CognitoUserProfile(
      username: current?.username,
      sub: current?.sub,
      email: current?.email,
      name: current?.name,
      picture: picture,
    );
    cachedUserProfile.value = next;
    final prefs = await SharedPreferences.getInstance();
    final cleaned = picture?.trim();
    if (cleaned == null || cleaned.isEmpty) {
      await prefs.remove(_cachedProfilePictureKey);
    } else {
      await prefs.setString(_cachedProfilePictureKey, cleaned);
    }
  }

  /// Updates the cached display name used across Profile and Account.
  Future<void> updateCachedName(String? name) async {
    final current = cachedUserProfile.value;
    final cleaned = name?.trim();
    final next = CognitoUserProfile(
      username: current?.username,
      sub: current?.sub,
      email: current?.email,
      name: (cleaned == null || cleaned.isEmpty) ? null : cleaned,
      picture: current?.picture,
    );
    cachedUserProfile.value = next;
    final prefs = await SharedPreferences.getInstance();
    if (cleaned == null || cleaned.isEmpty) {
      await prefs.remove(_cachedProfileNameKey);
    } else {
      await prefs.setString(_cachedProfileNameKey, cleaned);
    }
  }

  Future<void> _cacheUserProfile(Map<String, dynamic> profile) async {
    final snapshot = CognitoUserProfile.fromMap(profile);
    cachedUserProfile.value = snapshot;
    final prefs = await SharedPreferences.getInstance();
    Future<void> write(String key, String? value) async {
      if (value == null || value.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
    }

    await Future.wait([
      write(_cachedProfileEmailKey, snapshot.email),
      write(_cachedProfileNameKey, snapshot.name),
      write(_cachedProfileUsernameKey, snapshot.username),
      write(_cachedProfileSubKey, snapshot.sub),
      write(_cachedProfilePictureKey, snapshot.picture),
    ]);
  }

  Future<void> _clearCachedUserProfile() async {
    cachedUserProfile.value = null;
    cachedAuthMethod.value = null;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.remove(_cachedProfileEmailKey),
      prefs.remove(_cachedProfileNameKey),
      prefs.remove(_cachedProfileUsernameKey),
      prefs.remove(_cachedProfileSubKey),
      prefs.remove(_cachedProfilePictureKey),
      prefs.remove(_cachedProfileAuthMethodKey),
    ]);
  }

  Future<Map<String, dynamic>> verifyCurrentUser() async {
    if (!_isConfigured) {
      throw StateError(
        'COGNITO_ISSUER and COGNITO_MOBILE_CLIENT_ID are required in the root .env file.',
      );
    }

    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw StateError('No active session. Please sign in again.');
    }

    final profile = await _verifyAccessTokenWithCognitoGetUser(token);
    if (profile == null) {
      throw StateError(
        'Session is invalid or the account no longer exists.',
      );
    }
    return profile;
  }

  Future<String?> _refreshAccessToken(String refreshToken) async {
    if (!_isConfigured) return null;
    try {
      final response = await _callCognitoIdp('InitiateAuth', {
        'AuthFlow': 'REFRESH_TOKEN_AUTH',
        'ClientId': _clientId,
        'AuthParameters': {'REFRESH_TOKEN': refreshToken},
      });

      final authResult = response['AuthenticationResult'];
      if (authResult is! Map<String, dynamic>) {
        return null;
      }

      await _saveFromAuthResult(authResult, fallbackRefreshToken: refreshToken);
      final refreshed = authResult['AccessToken']?.toString() ?? '';
      if (refreshed.isEmpty) {
        return null;
      }
      return refreshed;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _verifyAccessTokenWithCognitoGetUser(
    String accessToken,
  ) async {
    try {
      final response = await _callCognitoIdp('GetUser', {
        'AccessToken': accessToken,
      });
      final username = response['Username']?.toString() ?? '';
      if (username.isEmpty) {
        return null;
      }

      final attributes = <String, String>{};
      final rawAttributes = response['UserAttributes'];
      if (rawAttributes is List) {
        for (final item in rawAttributes) {
          if (item is Map<String, dynamic>) {
            final name = item['Name']?.toString() ?? '';
            final value = item['Value']?.toString() ?? '';
            if (name.isNotEmpty) {
              attributes[name] = value;
            }
          }
        }
      }

      final profile = <String, dynamic>{
        'username': username,
        'sub': attributes['sub'] ?? username,
        'email': attributes['email'],
        'name': attributes['name'],
        'picture': attributes['picture'],
      };
      // Fire-and-forget persistence; memory cache is set first.
      unawaited(_cacheUserProfile(profile));
      return profile;
    } on CognitoAuthException catch (error) {
      if (error.code == 'NotAuthorizedException' ||
          error.code == 'UserNotFoundException') {
        return null;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _callCognitoIdp(
    String action,
    Map<String, dynamic> payload,
  ) async {
    final client = http.Client();
    try {
      final response = await client.post(
        _cognitoEndpoint,
        headers: {
          'content-type': 'application/x-amz-json-1.1',
          'x-amz-target': 'AWSCognitoIdentityProviderService.$action',
        },
        body: jsonEncode(payload),
      );

      final body = response.body.isEmpty
          ? <String, dynamic>{}
          : (jsonDecode(response.body) as Map<String, dynamic>);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return body;
      }

      final rawType = (body['__type'] ?? body['code'] ?? 'CognitoError')
          .toString();
      final code = rawType.contains('#') ? rawType.split('#').last : rawType;
      final message =
          body['message']?.toString() ?? 'Sign-in request failed. Please try again.';
      throw CognitoAuthException(code, message);
    } finally {
      client.close();
    }
  }

  Future<void> _saveFromAuthResult(
    Map<String, dynamic> authResult, {
    String? fallbackRefreshToken,
  }) async {
    final accessToken = authResult['AccessToken']?.toString();
    final idToken = authResult['IdToken']?.toString();
    final refreshToken =
        authResult['RefreshToken']?.toString() ?? fallbackRefreshToken;
    final expiresInSeconds = int.tryParse('${authResult['ExpiresIn'] ?? ''}');

    if (accessToken == null || accessToken.isEmpty) {
      throw const CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Authentication response does not include an access token.',
      );
    }

    await _persistTokens(
      accessToken: accessToken,
      idToken: idToken,
      refreshToken: refreshToken,
      expiresAt: DateTime.now().add(
        Duration(seconds: expiresInSeconds ?? 14 * 60),
      ),
    );
  }

  Future<void> _persistTokens({
    required String accessToken,
    String? idToken,
    String? refreshToken,
    required DateTime expiresAt,
  }) async {
    await _storage.write(key: 'access_token', value: accessToken);
    if (idToken != null && idToken.isNotEmpty) {
      await _storage.write(key: 'id_token', value: idToken);
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: 'refresh_token', value: refreshToken);
    }
    await _storage.write(key: 'expires_at', value: expiresAt.toIso8601String());
  }

  static bool get _isConfigured => _issuer.isNotEmpty && _clientId.isNotEmpty;
}

class _NativeSocialCredential {
  const _NativeSocialCredential({required this.idToken, this.fullName});

  final String idToken;
  final String? fullName;
}

class _SocialExchangeTokens {
  const _SocialExchangeTokens({
    required this.accessToken,
    required this.idToken,
    required this.expiresIn,
    this.refreshToken,
  });

  final String accessToken;
  final String idToken;
  final String? refreshToken;
  final int expiresIn;
}
