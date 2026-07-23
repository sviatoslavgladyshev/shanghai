import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/config/api_config.dart';
import '../core/constants/design_constants.dart';
import '../core/utils/platform_flags.dart';
import 'authenticated_api_client.dart';

// Emails that bypass all client-side usage limits. Extra addresses can be
// provided at launch with --dart-define=ATENO_ADMIN_EMAILS=a@b.com,c@d.com.
const _builtInAdminEmails = {'glsvyatoslav@gmail.com'};
const _adminEmailsFromEnvironment = String.fromEnvironment(
  'ATENO_ADMIN_EMAILS',
);

class UsageStats {
  static const int freeDesignLimit = 3;
  static const int proMonthlyGenerationLimit = 12;

  final int roomsScanned;
  final int designsCreated;
  final int productsSaved;
  final int streakDays;
  final int scanLimit;
  final int scansUsed;
  final int scansRemaining;
  final String? usagePeriodKey;
  final DateTime? usageResetAt;
  final int freeAttemptsLimit;
  final int freeAttemptsUsed;
  final int freeAttemptsRemaining;
  final bool isSubscribed;
  final String subscriptionStatus;
  final String? subscriptionPlan;
  final String entitlementSource;
  final bool? trialActive;
  final bool isAdmin;
  final DateTime fetchedAt;
  // Plan-level facts fetched from the backend (interra_backend's
  // ATENO_PRO_GENERATION_LIMIT / ATENO_REIMAGINE_CONCEPT_COUNT env vars) —
  // these are what the Pro plan offers, not what's left for this user right
  // now. Default to the static fallback constants until a real value has
  // been fetched (cold start / offline).
  final int proGenerationLimit;
  final int reimagineConceptsPerRun;

  const UsageStats({
    required this.roomsScanned,
    required this.designsCreated,
    required this.productsSaved,
    required this.streakDays,
    required this.scanLimit,
    required this.scansUsed,
    required this.scansRemaining,
    required this.usagePeriodKey,
    required this.usageResetAt,
    required this.freeAttemptsLimit,
    required this.freeAttemptsUsed,
    required this.freeAttemptsRemaining,
    required this.isSubscribed,
    required this.subscriptionStatus,
    required this.subscriptionPlan,
    required this.entitlementSource,
    required this.trialActive,
    this.isAdmin = false,
    required this.fetchedAt,
    this.proGenerationLimit = proMonthlyGenerationLimit,
    this.reimagineConceptsPerRun = defaultReimagineConceptsPerRun,
  });

  int get usedScans => scansUsed;
  int get effectiveScanLimit => isAdmin
      ? 0
      : isReviewSensitiveIos
      ? (scanLimit > 0
            ? math.min(scanLimit, atenoFreeUsageLimit)
            : atenoFreeUsageLimit)
      : scanLimit;
  int get effectiveScansRemaining => effectiveScanLimit > 0
      ? (effectiveScanLimit - scansUsed).clamp(0, effectiveScanLimit)
      : scansRemaining;
  bool get hasServerLimit => effectiveScanLimit > 0;
  bool get isLimitReached => hasServerLimit && scansUsed >= effectiveScanLimit;
  bool get hasFreeAttemptsRemaining =>
      isSubscribed || freeAttemptsRemaining > 0;
  bool get shouldShowPaywall =>
      !isAdmin && !isSubscribed && freeAttemptsRemaining <= 0;
  bool get isTrial => trialActive == true;
  bool get isPro => isSubscribed && !isTrial && !isAdmin;
  bool get isFree => !isSubscribed && !isAdmin;
  bool get canRefine => isAdmin || isSubscribed || freeAttemptsRemaining > 0;
  bool get canReimagine => isAdmin || isSubscribed;
  int get activeGenerationLimit => isAdmin
      ? 0
      : isSubscribed
      ? (effectiveScanLimit > 0
            ? effectiveScanLimit
            : proMonthlyGenerationLimit)
      : freeAttemptsLimit;
  int get activeGenerationsUsed => isAdmin
      ? 0
      : isSubscribed
      ? scansUsed
      : freeAttemptsUsed;
  int get activeGenerationsRemaining => isAdmin
      ? 9999
      : isSubscribed
      ? (effectiveScanLimit > 0
            ? effectiveScansRemaining
            : (proMonthlyGenerationLimit - scansUsed).clamp(
                0,
                proMonthlyGenerationLimit,
              ))
      : freeAttemptsRemaining;
  bool get isActiveGenerationLimitReached =>
      activeGenerationLimit > 0 &&
      activeGenerationsUsed >= activeGenerationLimit;
  String get accessLabel {
    if (isAdmin) return 'Admin';
    if (isTrial) return 'Trial';
    if (isSubscribed) {
      final plan = subscriptionPlan?.trim();
      if (plan != null && plan.isNotEmpty) {
        return plan
            .replaceAll(RegExp(r'[_-]+'), ' ')
            .trim()
            .split(RegExp(r'\s+'))
            .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
            .join(' ');
      }
      return 'Pro';
    }
    return 'Free';
  }
}

class UsageService {
  UsageService._();

  // Was 1 minute — short enough that just browsing another screen (All
  // Designs, usage detail, etc.) for a bit made this look stale by the time
  // the user returned to Home, forcing a real network refetch (and the
  // visible reload/delay that came with it) even though nothing about usage
  // had actually changed. Actions that do change usage (generation, purchase)
  // already force-refresh explicitly, so a longer idle TTL only affects
  // casual navigation, not correctness after a real usage-changing action.
  static const Duration _cacheTtl = Duration(minutes: 5);

  static UsageStats? _cached;
  static DateTime? _cacheTimestamp;
  static String? _cachedUid;
  static Future<UsageStats?>? _ongoingFetch;
  static String? _ongoingFetchUid;

  /// Fires whenever the cache is written or cleared. Widgets can listen to
  /// stay in sync without polling or duplicating fetch logic.
  static final ValueNotifier<UsageStats?> notifier = ValueNotifier(null);

  static UsageStats? get cachedStats {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUid != currentUid) {
      return null;
    }
    return _cached;
  }

  // Plan-level limits, preferring whatever was last fetched from the
  // backend over the compiled-in fallback constants. Marketing/error copy
  // should read these instead of `UsageStats.*` directly so it stays
  // accurate the moment a fresh fetch lands, without needing a rebuild.
  static int get liveFreeDesignLimit =>
      cachedStats?.freeAttemptsLimit ?? UsageStats.freeDesignLimit;
  static int get liveProGenerationLimit =>
      cachedStats?.proGenerationLimit ?? UsageStats.proMonthlyGenerationLimit;
  static int get liveReimagineConceptsPerRun =>
      cachedStats?.reimagineConceptsPerRun ?? defaultReimagineConceptsPerRun;

  static bool hasFreshCache() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUid != currentUid) {
      return false;
    }
    final cached = _cached;
    final cacheTimestamp = _cacheTimestamp;
    if (cached == null || cacheTimestamp == null) {
      return false;
    }
    return DateTime.now().difference(cacheTimestamp) < _cacheTtl;
  }

  static void clearCache() {
    _cached = null;
    _cacheTimestamp = null;
    _cachedUid = null;
    _ongoingFetch = null;
    _ongoingFetchUid = null;
    notifier.value = null;
  }

  static void setCache(UsageStats stats) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) {
      clearCache();
      return;
    }
    _cached = stats;
    _cacheTimestamp = DateTime.now();
    _cachedUid = currentUid;
    notifier.value = stats;
  }

  static Future<UsageStats?> fetchUsageStats({
    bool forceRefresh = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      clearCache();
      return null;
    }

    if (_cachedUid != null && _cachedUid != user.uid) {
      clearCache();
    }

    if (!forceRefresh &&
        _cached != null &&
        _cachedUid == user.uid &&
        _cacheTimestamp != null &&
        DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
      return _cached;
    }

    if (_ongoingFetch != null && _ongoingFetchUid == user.uid) {
      return _ongoingFetch!;
    }

    final fetch = () async {
      final uri = Uri.parse(ApiConfig.endpoint('/users/me/stats'));

      final response = await AuthenticatedApiClient.requestJson(
        method: 'GET',
        uri: uri,
        user: user,
        moderationSource: 'usage_service',
      );
      final payload = response.envelopeOrThrow(
        fallbackMessage: 'Usage stats request failed.',
      );

      final statsRaw = payload['stats'] is Map
          ? Map<String, dynamic>.from(payload['stats'])
          : payload;
      final stats = parseStatsPayload(statsRaw);
      if (stats == null) {
        throw Exception('Invalid stats payload');
      }

      if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return stats;
      }

      setCache(stats);
      return stats;
    }();

    _ongoingFetch = fetch;
    _ongoingFetchUid = user.uid;
    try {
      return await fetch;
    } finally {
      if (identical(_ongoingFetch, fetch)) {
        _ongoingFetch = null;
        _ongoingFetchUid = null;
      }
    }
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static String? _normalizeEmail(Object? value) {
    final email = value?.toString().trim().toLowerCase();
    return email == null || email.isEmpty ? null : email;
  }

  static Set<String> _configuredAdminEmails() {
    final emails = <String>{..._builtInAdminEmails};
    for (final value in _adminEmailsFromEnvironment.split(RegExp(r'[,;\s]+'))) {
      final email = _normalizeEmail(value);
      if (email != null) emails.add(email);
    }
    return emails;
  }

  static Set<String> _currentUserEmails() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const <String>{};

    final emails = <String>{};
    final primaryEmail = _normalizeEmail(user.email);
    if (primaryEmail != null) emails.add(primaryEmail);

    for (final provider in user.providerData) {
      final providerEmail = _normalizeEmail(provider.email);
      if (providerEmail != null) emails.add(providerEmail);
    }

    return emails;
  }

  static bool _isAdminEmail(Object? value) {
    final email = _normalizeEmail(value);
    if (email == null) return false;
    return _configuredAdminEmails().contains(email);
  }

  static bool _isCurrentUserAdmin() {
    try {
      final adminEmails = _configuredAdminEmails();
      return _currentUserEmails().any(adminEmails.contains);
    } catch (_) {
      return false;
    }
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static UsageStats? parseStatsPayload(dynamic raw) {
    if (raw is! Map) {
      return null;
    }

    final statsRaw = Map<String, dynamic>.from(raw);
    final scanUsageRaw = statsRaw['scanUsage'] is Map
        ? Map<String, dynamic>.from(statsRaw['scanUsage'])
        : const <String, dynamic>{};
    final scanLimit = _toInt(
      scanUsageRaw['limit'] ?? statsRaw['scanLimit'] ?? statsRaw['limit'],
    );
    final scansUsed = _toInt(
      scanUsageRaw['used'] ?? statsRaw['scansUsed'] ?? statsRaw['used'],
    );
    final scansRemaining = _toInt(
      scanUsageRaw['remaining'] ??
          statsRaw['scansRemaining'] ??
          statsRaw['remaining'],
    );
    final isAdmin =
        statsRaw['isAdmin'] == true ||
        _isAdminEmail(statsRaw['email']) ||
        _isAdminEmail(statsRaw['userEmail']) ||
        _isCurrentUserAdmin();

    return UsageStats(
      roomsScanned: _toInt(statsRaw['roomsScanned']),
      designsCreated: _toInt(statsRaw['designsCreated']),
      productsSaved: _toInt(statsRaw['productsSaved']),
      streakDays: _toInt(statsRaw['streakDays']),
      scanLimit: isAdmin ? 0 : scanLimit,
      scansUsed: isAdmin ? 0 : scansUsed,
      scansRemaining: isAdmin ? 9999 : scansRemaining,
      usagePeriodKey: (scanUsageRaw['periodKey'] ?? statsRaw['usagePeriodKey'])
          ?.toString(),
      usageResetAt: _toDateTime(
        scanUsageRaw['resetAt'] ?? statsRaw['usageResetAt'],
      ),
      freeAttemptsLimit: _toInt(statsRaw['freeAttemptsLimit']),
      freeAttemptsUsed: _toInt(statsRaw['freeAttemptsUsed']),
      freeAttemptsRemaining: isAdmin
          ? 9999
          : _toInt(statsRaw['freeAttemptsRemaining']),
      isSubscribed: statsRaw['isSubscribed'] == true || isAdmin,
      subscriptionStatus: isAdmin
          ? 'admin'
          : statsRaw['subscriptionStatus']?.toString() ?? 'none',
      subscriptionPlan: statsRaw['subscriptionPlan']?.toString(),
      entitlementSource: isAdmin
          ? 'admin'
          : statsRaw['entitlementSource']?.toString() ?? 'fallback',
      trialActive: statsRaw['trialActive'] is bool
          ? statsRaw['trialActive'] as bool
          : null,
      isAdmin: isAdmin,
      fetchedAt: DateTime.now(),
      proGenerationLimit: _toIntOrFallback(
        statsRaw['proGenerationLimit'],
        UsageStats.proMonthlyGenerationLimit,
      ),
      reimagineConceptsPerRun: _toIntOrFallback(
        statsRaw['reimagineConceptsPerRun'],
        defaultReimagineConceptsPerRun,
      ),
    );
  }

  static int _toIntOrFallback(dynamic value, int fallback) {
    final parsed = _toInt(value);
    return parsed > 0 ? parsed : fallback;
  }
}
