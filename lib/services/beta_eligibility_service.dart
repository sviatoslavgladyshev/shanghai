import "dart:convert";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:http/http.dart" as http;

import "../core/config/api_config.dart";
import "authenticated_api_client.dart";
import "moderation_guard_service.dart";

class BetaAccessInfo {
  final bool gatingEnabled;
  final bool allowed;
  final bool existingAccount;
  final String decision;
  final String tier;
  final String accessStatus;
  final String message;
  final String? productInterest;
  final String? platformInterest;
  final int spotsRemaining;
  final bool hasAvailableSeats;

  const BetaAccessInfo({
    required this.gatingEnabled,
    required this.allowed,
    required this.existingAccount,
    required this.decision,
    required this.tier,
    required this.accessStatus,
    required this.message,
    required this.productInterest,
    required this.platformInterest,
    required this.spotsRemaining,
    required this.hasAvailableSeats,
  });

  factory BetaAccessInfo.fromJson(Map<String, dynamic> json) {
    return BetaAccessInfo(
      gatingEnabled: json["gatingEnabled"] == true,
      allowed: json["allowed"] == true,
      existingAccount: json["existingAccount"] == true,
      decision: (json["decision"] ?? "pending").toString(),
      tier: (json["tier"] ?? "waitlist").toString(),
      accessStatus: (json["accessStatus"] ?? "pending").toString(),
      message: (json["message"] ?? "").toString(),
      productInterest: json["productInterest"]?.toString(),
      platformInterest: json["platformInterest"]?.toString(),
      spotsRemaining: (json["spotsRemaining"] as num?)?.toInt() ?? 0,
      hasAvailableSeats: json["hasAvailableSeats"] == true,
    );
  }
}

class BetaEligibilityResult {
  final BetaAccessInfo access;
  final Map<String, dynamic>? signup;

  const BetaEligibilityResult({required this.access, required this.signup});

  factory BetaEligibilityResult.fromJson(Map<String, dynamic> json) {
    final accessJson = json["betaAccess"] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json["betaAccess"] as Map<String, dynamic>)
        : (json["betaAccess"] is Map
              ? Map<String, dynamic>.from(json["betaAccess"] as Map)
              : <String, dynamic>{});
    final signupJson = json["signup"] is Map
        ? Map<String, dynamic>.from(json["signup"] as Map)
        : null;

    return BetaEligibilityResult(
      access: BetaAccessInfo.fromJson(accessJson),
      signup: signupJson,
    );
  }
}

class BetaEligibilityService {
  BetaEligibilityService._();

  static const Duration _cacheTtl = Duration(seconds: 20);

  static BetaEligibilityResult? _cached;
  static DateTime? _cacheAt;
  static String? _cachedUid;

  static void clearCache() {
    _cached = null;
    _cacheAt = null;
    _cachedUid = null;
  }

  static String? _platformInterestForApp() {
    if (kIsWeb) return null;

    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return "ios";
      case TargetPlatform.android:
        return "android";
      default:
        return null;
    }
  }

  static Future<BetaEligibilityResult> _parseEligibilityResponse({
    required http.Response response,
    required String uid,
  }) async {
    Object? payload;
    if (response.body.isNotEmpty) {
      try {
        payload = jsonDecode(response.body);
      } catch (_) {
        payload = null;
      }
    }
    final data = payload is Map
        ? Map<String, dynamic>.from(payload)
        : <String, dynamic>{};

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final blocked = await ModerationGuardService.handleHttpError(
        statusCode: response.statusCode,
        responseBody: response.body,
        source: "beta_eligibility",
      );
      if (blocked) {
        throw const AccountBannedException("This account is banned.");
      }

      final message =
          (data["message"] ?? data["error"] ?? "Unable to check beta access.")
              .toString();
      throw Exception(message);
    }

    final result = BetaEligibilityResult.fromJson(data);
    _cached = result;
    _cacheAt = DateTime.now();
    _cachedUid = uid;
    return result;
  }

  static Future<BetaEligibilityResult> fetchAppEligibility({
    bool forceRefresh = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      clearCache();
      throw StateError("No signed in user.");
    }

    if (_cachedUid != null && _cachedUid != user.uid) {
      clearCache();
    }

    if (!forceRefresh &&
        _cached != null &&
        _cachedUid == user.uid &&
        _cacheAt != null &&
        DateTime.now().difference(_cacheAt!) < _cacheTtl) {
      return _cached!;
    }

    try {
      final response = await AuthenticatedApiClient.get(
        Uri.parse(ApiConfig.endpoint("/users/me/beta-status")),
        user: user,
      );
      return await _parseEligibilityResponse(response: response, uid: user.uid);
    } catch (error) {
      if (error is AccountBannedException) {
        rethrow;
      }
      if (_cached != null && _cachedUid == user.uid) {
        return _cached!;
      }
      rethrow;
    }
  }

  static Future<BetaEligibilityResult> joinAppWaitlist() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      clearCache();
      throw StateError("No signed in user.");
    }

    final response = await AuthenticatedApiClient.post(
      Uri.parse(ApiConfig.endpoint("/users/me/beta-signup")),
      user: user,
      body: jsonEncode({
        "name": user.displayName,
        "productInterest": "app",
        "platformInterest": _platformInterestForApp(),
      }),
    );

    return _parseEligibilityResponse(response: response, uid: user.uid);
  }
}
