import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_config.dart';
import '../data/models/design.dart';
import 'authenticated_api_client.dart';
import 'design_service.dart';
import 'subscription_service.dart';
import 'usage_service.dart';

class HomeInitialData {
  final List<Design> designs;
  final UsageStats? usage;
  final SubscriptionSummary? subscription;

  const HomeInitialData({
    required this.designs,
    required this.usage,
    required this.subscription,
  });
}

class HomeInitialDataService {
  HomeInitialDataService._();

  static const String _diskKey = '_home_initial_v2';
  static const String _diskTsKey = '_home_initial_ts_v2';
  static const String _diskUidKey = '_home_initial_uid_v2';
  static const Duration _diskCacheTtl = Duration(hours: 24);

  /// The designs limit /home/initial payloads are fetched (and persisted)
  /// with — used to infer whether a payload holds the user's complete list.
  static const int _defaultDesignsLimit = 10;

  /// Reads the last successful network payload from disk and returns parsed
  /// data. Returns null if nothing is stored, the stored UID doesn't match the
  /// current user, or the entry is older than [_diskCacheTtl].
  static Future<HomeInitialData?> loadFromDisk() async {
    final sw = Stopwatch()..start();
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        debugPrint('[HomeInitialData] loadFromDisk: no current user');
        return null;
      }

      final prefs = await SharedPreferences.getInstance();
      debugPrint(
        '[HomeInitialData] loadFromDisk: SharedPreferences.getInstance() took ${sw.elapsedMilliseconds}ms',
      );

      if (prefs.getString(_diskUidKey) != uid) {
        debugPrint('[HomeInitialData] loadFromDisk: MISS — uid mismatch');
        return null;
      }

      final tsStr = prefs.getString(_diskTsKey);
      if (tsStr == null) {
        debugPrint('[HomeInitialData] loadFromDisk: MISS — no timestamp');
        return null;
      }
      final ts = DateTime.tryParse(tsStr);
      if (ts == null || DateTime.now().difference(ts) > _diskCacheTtl) {
        debugPrint(
          '[HomeInitialData] loadFromDisk: MISS — expired (age=${ts == null ? "?" : DateTime.now().difference(ts).inMinutes}min)',
        );
        return null;
      }

      final jsonStr = prefs.getString(_diskKey);
      if (jsonStr == null) {
        debugPrint('[HomeInitialData] loadFromDisk: MISS — no json');
        return null;
      }

      final payload = Map<String, dynamic>.from(jsonDecode(jsonStr));
      final result = HomeInitialData(
        designs: _parseDesigns(payload['designs']),
        usage: UsageService.parseStatsPayload(payload['usage']),
        subscription: _parseSubscription(payload['subscription']),
      );
      debugPrint(
        '[HomeInitialData] loadFromDisk: HIT — ${result.designs.length} designs, usage=${result.usage != null}, sub=${result.subscription != null} in ${sw.elapsedMilliseconds}ms',
      );
      return result;
    } catch (e) {
      debugPrint('[HomeInitialData] loadFromDisk: ERROR — $e');
      return null;
    }
  }

  /// Populates the in-memory service caches from already-parsed disk data so
  /// screens can render immediately without making a network call.
  static void populateCachesFrom(HomeInitialData data) {
    debugPrint(
      '[HomeInitialData] populateCachesFrom: ${data.designs.length} designs, usage=${data.usage != null}, sub=${data.subscription != null}',
    );
    DesignService.setCache(
      data.designs,
      // Disk payloads are always saved from limit-10 fetches; fewer designs
      // than that means the list is the user's complete set.
      fetchedAll: data.designs.length < _defaultDesignsLimit,
    );
    if (data.usage != null) UsageService.setCache(data.usage!);
    if (data.subscription != null) {
      SubscriptionService.setCache(data.subscription!);
    }
  }

  static Future<void> _saveToDisk(
    Map<String, dynamic> payload,
    String uid,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString(_diskKey, jsonEncode(payload)),
        prefs.setString(_diskTsKey, DateTime.now().toIso8601String()),
        prefs.setString(_diskUidKey, uid),
      ]);
    } catch (_) {
      // Disk write failure is non-fatal.
    }
  }

  static Future<void> clearDiskCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove(_diskKey),
        prefs.remove(_diskTsKey),
        prefs.remove(_diskUidKey),
      ]);
    } catch (_) {
      // Disk cache cleanup failure is non-fatal.
    }
  }

  static Future<HomeInitialData?> fetchAndCache({
    int designsLimit = 10,
    bool forceRefresh = false,
    bool preloadThumbnails = true,
  }) async {
    final sw = Stopwatch()..start();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final designsFresh = DesignService.hasFreshCache(minItems: 0);
    final usageFresh = UsageService.hasFreshCache();
    final subscriptionFresh = SubscriptionService.hasFreshCache();

    if (!forceRefresh && designsFresh && usageFresh && subscriptionFresh) {
      debugPrint(
        '[HomeInitialData] fetchAndCache: in-memory cache HIT, skipping network',
      );
      return HomeInitialData(
        designs: DesignService.cachedDesigns ?? const <Design>[],
        usage: UsageService.cachedStats,
        subscription: SubscriptionService.cachedSummary,
      );
    }

    // Designs (2min TTL) and subscription (5min TTL) outlive usage (1min
    // TTL), so a plain revisit to Home a minute or two after the last visit
    // used to fail the all-fresh check above and re-pull the *entire*
    // /home/initial payload — re-downloading designs and re-running
    // thumbnail precache just to refresh a usage counter. When every piece
    // already has *some* cached value, refresh only the stale piece(s)
    // through their own lightweight endpoints instead.
    final hasAnyCache =
        DesignService.cachedDesigns != null &&
        UsageService.cachedStats != null &&
        SubscriptionService.cachedSummary != null;
    if (!forceRefresh && hasAnyCache) {
      debugPrint(
        '[HomeInitialData] fetchAndCache: partial refresh '
        '(designsFresh=$designsFresh usageFresh=$usageFresh subscriptionFresh=$subscriptionFresh)',
      );
      final results = await Future.wait([
        designsFresh
            ? Future.value(DesignService.cachedDesigns!)
            : DesignService.fetchUserDesigns(
                limit: designsLimit,
                forceRefresh: true,
              ),
        usageFresh
            ? Future.value(UsageService.cachedStats)
            : UsageService.fetchUsageStats(
                forceRefresh: true,
              ).catchError((_) => null),
        subscriptionFresh
            ? Future.value(SubscriptionService.cachedSummary)
            : SubscriptionService.fetchSummary(
                forceRefresh: true,
              ).catchError((_) => null),
      ]);

      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;

      return HomeInitialData(
        designs: (results[0] as List<Design>).take(designsLimit).toList(),
        usage: results[1] as UsageStats?,
        subscription: results[2] as SubscriptionSummary?,
      );
    }

    debugPrint(
      '[HomeInitialData] fetchAndCache: network fetch START (forceRefresh=$forceRefresh)',
    );
    final response = await AuthenticatedApiClient.requestJson(
      method: 'GET',
      uri: Uri.parse(
        ApiConfig.endpoint('/home/initial'),
      ).replace(queryParameters: {'limit': '$designsLimit'}),
      user: user,
      moderationSource: 'home_initial_data',
    );
    debugPrint(
      '[HomeInitialData] fetchAndCache: network response ${response.statusCode} in ${sw.elapsedMilliseconds}ms',
    );

    if (!response.isSuccess) {
      // /home/initial not deployed yet — fall back to individual endpoints that
      // are already live (/designs and /users/me/stats).
      debugPrint(
        '[HomeInitialData] fetchAndCache: /home/initial unavailable (${response.statusCode}), falling back to separate endpoints',
      );
      return _fetchFromSeparateEndpoints(
        user: user,
        limit: designsLimit,
        preloadThumbnails: preloadThumbnails,
      );
    }

    final payload = response.envelopeOrThrow(
      fallbackMessage: 'Unknown home payload error.',
    );

    final designs = _parseDesigns(payload['designs']);
    final usage = UsageService.parseStatsPayload(payload['usage']);
    final subscription = _parseSubscription(payload['subscription']);

    if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;

    DesignService.setCache(designs, fetchedAll: designs.length < designsLimit);
    if (usage != null) {
      UsageService.setCache(usage);
    }
    if (subscription != null) {
      SubscriptionService.setCache(subscription);
    }

    debugPrint(
      '[HomeInitialData] fetchAndCache: DONE — ${designs.length} designs, usage=${usage != null}, sub=${subscription != null} in ${sw.elapsedMilliseconds}ms total',
    );
    unawaited(_saveToDisk(payload, user.uid));

    if (preloadThumbnails) {
      debugPrint('[HomeInitialData] fetchAndCache: preloading thumbnails...');
      await _preloadRecentThumbnails(designs);
      debugPrint(
        '[HomeInitialData] fetchAndCache: thumbnails ready in ${sw.elapsedMilliseconds}ms total',
      );
    }

    return HomeInitialData(
      designs: designs,
      usage: usage,
      subscription: subscription,
    );
  }

  /// Fallback for when /home/initial is not yet deployed. Fetches designs and
  /// usage in parallel via their individual working endpoints, populates the
  /// in-memory caches, and writes a synthetic disk entry so the next cold
  /// start can skip the network entirely.
  static Future<HomeInitialData?> _fetchFromSeparateEndpoints({
    required User user,
    int limit = 10,
    bool preloadThumbnails = true,
  }) async {
    final sw = Stopwatch()..start();
    debugPrint('[HomeInitialData] _fetchFromSeparateEndpoints: START');

    final results = await Future.wait([
      DesignService.fetchUserDesigns(limit: limit, forceRefresh: true),
      UsageService.fetchUsageStats(forceRefresh: true).catchError((_) => null),
      SubscriptionService.fetchSummary(
        forceRefresh: true,
      ).catchError((_) => null),
    ]);

    if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;

    final designs = results[0] as List<Design>;
    final usage = results[1] as UsageStats?;
    final subscription = results[2] as SubscriptionSummary?;

    debugPrint(
      '[HomeInitialData] _fetchFromSeparateEndpoints: DONE — ${designs.length} designs, usage=${usage != null}, sub=${subscription != null} in ${sw.elapsedMilliseconds}ms',
    );

    // DesignService.fetchUserDesigns and UsageService.fetchUsageStats already
    // call setCache internally, so in-memory caches are warm.
    // Note: we skip the disk save here because Design has no toMap serializer.
    // The disk cache will be populated naturally once /home/initial is deployed.

    if (preloadThumbnails) {
      debugPrint(
        '[HomeInitialData] _fetchFromSeparateEndpoints: preloading thumbnails...',
      );
      await _preloadRecentThumbnails(designs);
      debugPrint(
        '[HomeInitialData] _fetchFromSeparateEndpoints: thumbnails ready in ${sw.elapsedMilliseconds}ms total',
      );
    }

    return HomeInitialData(
      designs: designs,
      usage: usage,
      subscription: subscription,
    );
  }

  static List<Design> _parseDesigns(dynamic raw) {
    if (raw is! List) {
      return const <Design>[];
    }

    return raw
        .whereType<Map>()
        .map((item) => Design.fromMap(Map<String, dynamic>.from(item)))
        .where((design) => design.id.trim().isNotEmpty)
        .toList(growable: false);
  }

  static SubscriptionSummary? _parseSubscription(dynamic raw) {
    if (raw is! Map) return null;
    return SubscriptionSummary.fromJson(Map<String, dynamic>.from(raw));
  }

  static Future<void> _preloadRecentThumbnails(List<Design> designs) async {
    try {
      await DesignService.preloadDesignThumbnails(
        designs.where((design) => design.hasRenderablePreview).toList(),
        maxCount: 4,
      ).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Thumbnail warmup should never block opening the app.
    }
  }
}
