import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/api_config.dart';
import 'authenticated_api_client.dart';

class OnboardingProgressService {
  OnboardingProgressService._();

  static const String _storagePrefix = 'post_signup_onboarding_progress_v1';
  static Timer? _backendSaveDebounce;

  static String _keyForUid(String uid) => '$_storagePrefix:$uid';

  static String _keyForCurrentUser() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
    return _keyForUid(uid);
  }

  static Future<void> save(Map<String, dynamic> state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyForCurrentUser(), jsonEncode(state));

    // Debounce backend sync to avoid spamming the API on every setState
    _backendSaveDebounce?.cancel();
    _backendSaveDebounce = Timer(const Duration(seconds: 2), () {
      _saveToBackend(state);
    });
  }

  static void _saveToBackend(Map<String, dynamic> state) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    () async {
      try {
        await AuthenticatedApiClient.post(
          Uri.parse(ApiConfig.endpoint('/onboarding/progress')),
          user: user,
          body: state,
        );
      } catch (_) {}
    }();
  }

  static Future<Map<String, dynamic>?> load() async {
    // Local cache is primary — fast and works offline
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyForCurrentUser());
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }

    // Fallback: load from backend (new device / reinstall)
    return _loadFromBackend();
  }

  static Future<Map<String, dynamic>?> _loadFromBackend() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final response = await AuthenticatedApiClient.get(
        Uri.parse(ApiConfig.endpoint('/onboarding/status')),
        user: user,
      );
      if (response.statusCode != 200) return null;
      final payload = jsonDecode(response.body);
      if (payload is! Map) return null;
      final onboarding = payload['onboarding'];
      if (onboarding is! Map) return null;
      final lastStep = onboarding['lastStep'];
      if (lastStep is! Map) return null;
      return lastStep.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    _backendSaveDebounce?.cancel();
    _backendSaveDebounce = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyForCurrentUser());
  }

  static Future<void> migrateAnonymousProgressToCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final prefs = await SharedPreferences.getInstance();
    final anonymousKey = _keyForUid('anonymous');
    final userKey = _keyForUid(user.uid);
    final anonymousState = prefs.getString(anonymousKey);
    if (anonymousState == null || anonymousState.isEmpty) return;

    final existingUserState = prefs.getString(userKey);
    if (existingUserState == null || existingUserState.isEmpty) {
      await prefs.setString(userKey, anonymousState);
    }

    await prefs.remove(anonymousKey);
  }
}
