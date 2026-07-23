import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart' show ValueNotifier, debugPrint;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/api_config.dart';
import 'authenticated_api_client.dart';
import 'design_service.dart';
import 'home_initial_data_service.dart';
import 'onboarding_progress_service.dart';
import 'scan_recovery_service.dart';
import 'subscription_service.dart';
import 'three_d_generation_recovery_service.dart';
import 'usage_service.dart';

enum AccountRecoveryAction { recover, fresh }

class AccountRecoveryAvailableException implements Exception {
  final DateTime? recoverableUntil;
  final int recoveryWindowDays;

  const AccountRecoveryAvailableException({
    this.recoverableUntil,
    this.recoveryWindowDays = 14,
  });

  @override
  String toString() => 'AccountRecoveryAvailableException';
}

/// Thin wrapper around Firebase Auth + Google Sign-In (v7 API).
///
/// All methods are static so they can be called from anywhere without
/// instantiating or injecting a service object.
class AuthService {
  AuthService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // RESTORED TO INSTANCE (v7 API requirement)
  static final GoogleSignIn _google = GoogleSignIn.instance;

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static bool _googleInitialized = false;
  static final ValueNotifier<bool?> guestModeListenable = ValueNotifier(null);
  static const String _guestModeEnabledKey = 'guest_mode_enabled_v1';

  // Web client ID from google-services.json (type-3 OAuth client).
  // Required by Credential Manager on Android 14+ to build a valid ID-token
  // request; without it the framework maps the error to "cancelled".
  static const String _webClientId =
      '560941459989-gsnfkj1qafo1bplg0lhne2siivop2sh5.apps.googleusercontent.com';

  /// Must be called once before any sign-in attempt.
  static Future<void> _ensureGoogleInitialized() async {
    if (!_googleInitialized) {
      debugPrint(
        '[AuthService] Initializing GoogleSignIn with serverClientId=$_webClientId',
      );
      await _google.initialize(serverClientId: _webClientId);
      _googleInitialized = true;
      debugPrint('[AuthService] GoogleSignIn initialized');
    }
  }

  // ---------------------------------------------------------------------------
  // Reactive stream – use this in a StreamBuilder to gate the UI.
  // ---------------------------------------------------------------------------

  /// Emits the current [User] (or null) whenever auth state changes.
  ///
  /// Cached as a single instance rather than a getter that calls
  /// `_auth.authStateChanges()` fresh each time: `StreamBuilder` resubscribes
  /// whenever `oldWidget.stream != widget.stream` (reference equality), so a
  /// getter that returns a new Stream object on every access made
  /// AuthGate's StreamBuilder tear down and resubscribe on *every* rebuild —
  /// briefly resetting to ConnectionState.waiting (ie. the splash screen)
  /// before the new subscription replayed the current user. That momentary
  /// splash→main key change is what was forcing AnimatedSwitcher to treat it
  /// as a genuinely different child and remount the entire MainHost/HomeScreen
  /// subtree (and play its fade transition) on every single AuthGate
  /// rebuild, not just real sign-in/sign-out events.
  static final Stream<User?> authStateChanges = _auth.authStateChanges();

  /// The currently-signed-in user, or null.
  static User? get currentUser => _auth.currentUser;
  static bool get isAnonymousUser => currentUser?.isAnonymous == true;
  static bool get isGuestModeEnabled => guestModeListenable.value == true;
  static bool get isGuestSession =>
      isGuestModeEnabled && (currentUser == null || isAnonymousUser);

  static Future<void> restoreLocalSessionState() async {
    if (guestModeListenable.value != null) return;
    final prefs = await SharedPreferences.getInstance();
    guestModeListenable.value = prefs.getBool(_guestModeEnabledKey) ?? false;
  }

  static Future<void> continueAsGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestModeEnabledKey, true);
    guestModeListenable.value = true;
  }

  static Future<void> exitGuestMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_guestModeEnabledKey, false);
    guestModeListenable.value = false;
  }

  static Future<void> _finalizeAuthenticatedSession() async {
    await exitGuestMode();
    await OnboardingProgressService.migrateAnonymousProgressToCurrentUser();
  }

  static Future<User?> ensureGuestAuthSession() async {
    final existing = _auth.currentUser;
    if (existing != null) {
      return existing;
    }
    if (!isGuestModeEnabled) {
      return null;
    }

    debugPrint('[AuthService] Creating anonymous Firebase session for guest');
    final credential = await _auth.signInAnonymously();
    return credential.user;
  }

  // ---------------------------------------------------------------------------
  // Google Sign-In
  // ---------------------------------------------------------------------------

  /// Starts the interactive Google Sign-In flow and links the result to
  /// Firebase Auth.  Returns the [UserCredential] on success or `null` if
  /// the user cancelled the picker.
  static Future<UserCredential?> signInWithGoogle() async {
    try {
      debugPrint('[AuthService] Starting Google Sign-In…');
      await _ensureGoogleInitialized();

      final GoogleSignInAccount googleUser = await _google.authenticate();
      debugPrint('[AuthService] Google account: ${googleUser.email}');

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      await _finalizeAuthenticatedSession();
      debugPrint('[AuthService] Firebase user: ${userCredential.user?.uid}');

      return userCredential;
    } on GoogleSignInException catch (e) {
      debugPrint(
        '[AuthService] GoogleSignInException code=${e.code} description=${e.description} details=${e.details}',
      );
      final isAndroidCredentialReauthFailure =
          _isAndroidCredentialReauthFailure(e);
      final shouldFallbackToFirebaseProvider =
          e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError ||
          isAndroidCredentialReauthFailure;
      if (shouldFallbackToFirebaseProvider) {
        if (isAndroidCredentialReauthFailure) {
          debugPrint(
            '[AuthService] Android Credential Manager reauth failed; clearing session and retrying via Firebase provider',
          );
          try {
            await _google.signOut();
          } catch (signOutError) {
            debugPrint(
              '[AuthService] Google signOut before provider fallback failed (non-blocking): $signOutError',
            );
          }
        }
        debugPrint(
          '[AuthService] Falling back to Firebase signInWithProvider for Google',
        );
        final userCredential = await _signInWithFirebaseProviderFallback();
        await _finalizeAuthenticatedSession();
        return userCredential;
      }
      if (e.code == GoogleSignInExceptionCode.canceled) {
        debugPrint('[AuthService] User cancelled Google Sign-In');
        return null;
      }
      rethrow;
    } catch (e, st) {
      debugPrint('[AuthService] signInWithGoogle error: $e\n$st');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Apple Sign-In
  // ---------------------------------------------------------------------------

  /// Starts interactive Apple Sign-In and links the result to Firebase Auth.
  ///
  /// Returns [UserCredential] on success or `null` when user cancels.
  static Future<UserCredential?> signInWithApple() async {
    try {
      debugPrint('[AuthService] Starting Apple Sign-In…');

      final isAvailable = await SignInWithApple.isAvailable();
      if (!isAvailable) {
        throw StateError('Sign in with Apple is not available on this device.');
      }

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final idToken = appleCredential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Apple Sign-In failed: missing identity token.');
      }

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: idToken,
        accessToken: appleCredential.authorizationCode,
      );

      final userCredential = await _auth.signInWithCredential(oauthCredential);
      await _updateAppleDisplayNameIfNeeded(
        userCredential.user,
        appleCredential,
      );
      await _finalizeAuthenticatedSession();

      debugPrint(
        '[AuthService] Apple sign-in success: ${userCredential.user?.uid}',
      );
      return userCredential;
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        debugPrint('[AuthService] User cancelled Apple Sign-In');
        return null;
      }
      debugPrint('[AuthService] Apple Sign-In auth exception: $e');
      rethrow;
    } catch (e, st) {
      debugPrint('[AuthService] signInWithApple error: $e\n$st');
      rethrow;
    }
  }

  static Future<void> _updateAppleDisplayNameIfNeeded(
    User? user,
    AuthorizationCredentialAppleID appleCredential,
  ) async {
    if (user == null) return;
    if ((user.displayName ?? '').trim().isNotEmpty) return;

    final given = (appleCredential.givenName ?? '').trim();
    final family = (appleCredential.familyName ?? '').trim();
    final composed = [
      given,
      family,
    ].where((v) => v.isNotEmpty).join(' ').trim();
    if (composed.isEmpty) return;

    try {
      await user.updateDisplayName(composed);
      await user.reload();
      debugPrint('[AuthService] Apple display name captured: $composed');
    } catch (e) {
      debugPrint('[AuthService] Failed to store Apple display name: $e');
    }
  }

  static bool _isAndroidCredentialReauthFailure(GoogleSignInException e) {
    if (e.code != GoogleSignInExceptionCode.canceled) return false;
    final description = (e.description ?? '').toLowerCase();
    final details = '${e.details ?? ''}'.toLowerCase();
    return description.contains('account reauth failed') ||
        details.contains('account reauth failed');
  }

  static Future<UserCredential> _signInWithFirebaseProviderFallback() async {
    final userCredential = await _auth.signInWithProvider(GoogleAuthProvider());
    return userCredential;
  }

  // ---------------------------------------------------------------------------
  // Firestore user document
  // ---------------------------------------------------------------------------

  /// Creates or updates the user document in `users/{uid}` with the latest
  /// profile info from Firebase Auth.
  static Future<void> _saveUserToFirestore(User? user) async {
    if (user == null) return;
    final doc = _db.collection('users').doc(user.uid);
    final snap = await doc.get();
    final isNewUser = !snap.exists;

    final data = <String, dynamic>{
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoURL': user.photoURL,
      'lastSignIn': FieldValue.serverTimestamp(),
    };

    if (isNewUser) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }

    await doc.set(data, SetOptions(merge: true));
    debugPrint(
      '[AuthService] User document saved to Firestore (new=$isNewUser)',
    );
  }

  /// Persists the signed-in user's profile to `users/{uid}`.
  ///
  /// This must only run after backend beta eligibility has allowed the app
  /// flow for the current account.
  static Future<void> ensureCurrentUserProfileDocument({
    AccountRecoveryAction? recoveryAction,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final response = await AuthenticatedApiClient.post(
        Uri.parse(ApiConfig.endpoint('/auth/sync')),
        user: user,
        body: jsonEncode({
          'displayName': user.displayName,
          'photoUrl': user.photoURL,
          if (recoveryAction != null) 'recoveryAction': recoveryAction.name,
        }),
      );

      if (response.statusCode == 409) {
        final payload = response.body.isNotEmpty
            ? jsonDecode(response.body)
            : null;
        final data = payload is Map ? Map<String, dynamic>.from(payload) : null;
        if (data?['code'] == 'ACCOUNT_RECOVERY_AVAILABLE') {
          final details = data?['details'] is Map
              ? Map<String, dynamic>.from(data!['details'] as Map)
              : const <String, dynamic>{};
          final rawDate = details['recoverableUntil']?.toString();
          throw AccountRecoveryAvailableException(
            recoverableUntil: rawDate == null
                ? null
                : DateTime.tryParse(rawDate),
            recoveryWindowDays:
                (details['recoveryWindowDays'] as num?)?.toInt() ?? 14,
          );
        }
      }

      if (response.statusCode == 410) {
        debugPrint(
          '[AuthService] Backend profile sync refused: deletion window expired.',
        );
        await signOut();
        return;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      if (recoveryAction == AccountRecoveryAction.fresh) {
        await ScanRecoveryService.clearAll();
        await ThreeDGenerationRecoveryService.clearAll();
        DesignService.clearCache(hard: true);
        UsageService.clearCache();
        SubscriptionService.clearCache();
        await HomeInitialDataService.clearDiskCache();
        await OnboardingProgressService.clear();
      }
    } on AccountRecoveryAvailableException {
      rethrow;
    } catch (error) {
      // Safe fallback during migration: keep writing only profile fields
      // locally if backend sync is temporarily unavailable.
      debugPrint(
        '[AuthService] Backend profile sync failed, falling back: $error',
      );
      try {
        await _saveUserToFirestore(user);
      } catch (fallbackError) {
        // Non-fatal: the backend sync above is the source of truth and will
        // retry on a later app open. Right after sign-up the Firestore SDK's
        // own auth channel can lag the fresh ID token, so this client-side
        // fallback write can transiently fail with permission-denied.
        debugPrint(
          '[AuthService] Firestore profile fallback failed (non-fatal): $fallbackError',
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Sign-up completed flag
  // ---------------------------------------------------------------------------

  static String _signUpCompletedCacheKey(String uid) =>
      'sign_up_completed_cache_v1:$uid';

  static Future<void> _cacheSignUpCompleted(String uid, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_signUpCompletedCacheKey(uid), value);
  }

  static Future<bool?> _loadCachedSignUpCompleted(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_signUpCompletedCacheKey(uid))) return null;
    return prefs.getBool(_signUpCompletedCacheKey(uid));
  }

  /// Returns `true` if the current user has completed the sign-up flow.
  /// Returns `false` for new users or if the
  /// document doesn't exist yet.
  static Future<bool> isSignUpCompleted() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      final response = await AuthenticatedApiClient.get(
        Uri.parse(ApiConfig.endpoint('/onboarding/status')),
        user: user,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final payload = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : null;
      final data = payload is Map ? Map<String, dynamic>.from(payload) : null;
      final onboarding = data?['onboarding'] is Map
          ? Map<String, dynamic>.from(data!['onboarding'] as Map)
          : null;
      final completed = onboarding?['signUpCompleted'] == true;
      await _cacheSignUpCompleted(user.uid, completed);
      return completed;
    } catch (e) {
      debugPrint('[AuthService] isSignUpCompleted error: $e');
      // Temporary migration fallback for accounts that still have the legacy
      // profile flag cached locally. Remove once all active users have passed
      // through the server-owned onboarding document flow.
      try {
        final cachedSnap = await _db
            .collection('users')
            .doc(user.uid)
            .get(const GetOptions(source: Source.cache));
        if (cachedSnap.exists &&
            cachedSnap.data()?['signUpCompleted'] == true) {
          await _cacheSignUpCompleted(user.uid, true);
          return true;
        }
      } catch (_) {
        // Ignore cache failures.
      }
      final local = await _loadCachedSignUpCompleted(user.uid);
      return local ?? false;
    }
  }

  /// Marks the current user's sign-up as completed through the backend-owned
  /// onboarding document, never in the client-editable profile document.
  static Future<void> completeSignUp() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await ensureCurrentUserProfileDocument();

    final response = await AuthenticatedApiClient.post(
      Uri.parse(ApiConfig.endpoint('/onboarding/complete')),
      user: user,
      body: jsonEncode({
        'introPagesCompleted': true,
        'questionnaireCompleted': true,
        'demoScanCompleted': true,
        'signUpCompleted': true,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}');
    }

    await _cacheSignUpCompleted(user.uid, true);
    await OnboardingProgressService.clear();
    debugPrint('[AuthService] Sign-up marked as completed');
  }

  // ---------------------------------------------------------------------------
  // Re-authentication
  // ---------------------------------------------------------------------------

  /// Re-authenticates the current user silently using cached Google credentials.
  /// Required before sensitive operations like account deletion.
  static Future<void> reauthenticate() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No signed-in user');

    final providerIds = user.providerData
        .map((info) => info.providerId)
        .toSet();
    if (providerIds.contains('apple.com')) {
      await user.reauthenticateWithProvider(OAuthProvider('apple.com'));
      debugPrint('[AuthService] Re-authenticated with Apple provider');
      return;
    }

    if (!providerIds.contains(GoogleAuthProvider.PROVIDER_ID)) {
      debugPrint(
        '[AuthService] Re-authentication skipped for unsupported providers: '
        '$providerIds',
      );
      return;
    }

    await _ensureGoogleInitialized();

    // Try silent (no UI) first.
    final googleUser = await _google.attemptLightweightAuthentication();
    if (googleUser != null) {
      final googleAuth = googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      await user.reauthenticateWithCredential(credential);
      debugPrint('[AuthService] Re-authenticated silently');
      return;
    }

    // Fallback: interactive flow (should rarely happen).
    final interactiveUser = await _google.authenticate();
    final interactiveAuth = interactiveUser.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: interactiveAuth.idToken,
    );
    await user.reauthenticateWithCredential(credential);
    debugPrint('[AuthService] Re-authenticated interactively');
  }

  // ---------------------------------------------------------------------------
  // Sign out
  // ---------------------------------------------------------------------------

  static Future<void> signOut() async {
    debugPrint('[AuthService] Signing out…');
    await ScanRecoveryService.clearAll();
    await ThreeDGenerationRecoveryService.clearAll();
    DesignService.clearCache(hard: true);
    UsageService.clearCache();
    SubscriptionService.clearCache();
    await HomeInitialDataService.clearDiskCache();
    await OnboardingProgressService.clear();
    try {
      await _google.signOut();
    } catch (e) {
      debugPrint('[AuthService] Google signOut skipped: $e');
    }
    await _auth.signOut();
    await exitGuestMode();
  }

  // ---------------------------------------------------------------------------
  // Delete account
  // ---------------------------------------------------------------------------

  /// Permanently deletes the currently signed-in Firebase user.
  ///
  /// The backend keeps the account recoverable for 14 days. This clears local
  /// state immediately and returns the app to the signed-out state.
  static Future<void> deleteAccount() async {
    debugPrint('[AuthService] Deleting account…');
    final user = _auth.currentUser;
    if (user == null) {
      debugPrint('[AuthService] No user to delete');
      return;
    }
    try {
      debugPrint('[AuthService] Re-authenticating before delete…');
      try {
        await reauthenticate();
      } catch (e) {
        debugPrint('[AuthService] Re-auth failed (continuing): $e');
      }

      final response = await AuthenticatedApiClient.delete(
        Uri.parse(ApiConfig.endpoint('/auth/delete-account')),
        user: user,
        includeContentType: false,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('[AuthService] deleteAccount error: $e');
      rethrow;
    } finally {
      await signOut();
    }
  }
}
