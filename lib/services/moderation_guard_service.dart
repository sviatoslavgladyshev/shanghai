import "dart:convert";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";

import "auth_service.dart";

class AccountBannedException implements Exception {
  final String message;
  final String? code;

  const AccountBannedException(this.message, {this.code = "ACCOUNT_BANNED"});

  @override
  String toString() => message;
}

class AccountModerationBlock {
  final String message;
  final String? code;
  final String? reason;
  final String? bannedAt;
  final String? uid;
  final String source;
  final DateTime createdAt;

  const AccountModerationBlock({
    required this.message,
    required this.source,
    required this.createdAt,
    this.code,
    this.reason,
    this.bannedAt,
    this.uid,
  });
}

class ModerationGuardService {
  ModerationGuardService._();

  static final ValueNotifier<AccountModerationBlock?> blockedState =
      ValueNotifier<AccountModerationBlock?>(null);

  static bool _isSigningOut = false;

  static void clearBlockedState() {
    blockedState.value = null;
  }

  static bool _isBannedPayload({
    required int statusCode,
    required Map<String, dynamic> payload,
  }) {
    final code = payload["code"]?.toString().trim().toUpperCase();
    if (code == "ACCOUNT_BANNED") return true;

    final moderationStatus = payload["moderationStatus"]
        ?.toString()
        .trim()
        .toLowerCase();
    if (moderationStatus == "banned") return true;

    if (payload["banned"] == true) return true;

    if (statusCode != 403) return false;
    final text = (payload["error"] ?? payload["message"] ?? "")
        .toString()
        .trim()
        .toLowerCase();
    return text.contains("account is banned") ||
        text.contains("this account is banned") ||
        text.contains("banned");
  }

  static Map<String, dynamic> _decodePayload(String? responseBody) {
    if (responseBody == null || responseBody.trim().isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // ignore invalid JSON payloads
    }
    return <String, dynamic>{};
  }

  static Future<void> reportBlocked({
    required String message,
    String? code,
    String? reason,
    String? bannedAt,
    required String source,
    bool forceSignOut = true,
  }) async {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    blockedState.value = AccountModerationBlock(
      message: message,
      code: code,
      reason: reason,
      bannedAt: bannedAt,
      source: source,
      uid: currentUid,
      createdAt: DateTime.now(),
    );

    if (!forceSignOut) return;
    if (_isSigningOut) return;
    _isSigningOut = true;
    try {
      await AuthService.signOut();
    } catch (_) {
      // ignore sign-out failures while enforcing moderation lock
    } finally {
      _isSigningOut = false;
    }
  }

  static Future<bool> handleHttpError({
    required int statusCode,
    required String? responseBody,
    String source = "api",
  }) async {
    final payload = _decodePayload(responseBody);
    if (!_isBannedPayload(statusCode: statusCode, payload: payload)) {
      return false;
    }

    await reportBlocked(
      message:
          (payload["error"] ?? payload["message"] ?? "This account is banned.")
              .toString(),
      code: payload["code"]?.toString(),
      reason: payload["banReason"]?.toString(),
      bannedAt: payload["bannedAt"]?.toString(),
      source: source,
      forceSignOut: true,
    );
    return true;
  }
}
