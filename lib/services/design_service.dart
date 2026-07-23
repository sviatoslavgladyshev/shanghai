import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart'
    show
        AppLifecycleState,
        BuildContext,
        ImageProvider,
        MemoryImage,
        ResizeImage,
        WidgetsBinding,
        debugPrint,
        precacheImage;
import 'package:http/http.dart' as http;

import '../core/config/api_config.dart';
import '../core/utils/platform_flags.dart';
import '../core/utils/storage_url_utils.dart';
import '../data/models/design.dart';
import '../data/models/furniture_item.dart';
import 'api_exceptions.dart';
import 'authoritative_generation_models.dart';
import 'authenticated_api_client.dart';
import 'moderation_guard_service.dart';

/// Service for managing user designs in Firestore.
class DesignStatusSnapshot {
  final String designId;
  final String? generationStatus;
  final BackendGenerationState backendGenerationState;
  final bool generationRecordExists;
  final bool generationRequestAccepted;
  final String? generationJobId;
  final bool generationActive;
  final bool generationTerminal;
  final bool twoDResultUsable;
  final bool designResultReady;
  final double? generationProgress;
  final String? generationError;
  final String? thumbnailUrl;
  final String? modelUrl;
  final String? threeDStatus;
  final BackendThreeDState backendThreeDState;
  final bool threeDRequestRecorded;
  final bool threeDRequestAccepted;
  final String? threeDJobId;
  final bool threeDActive;
  final bool threeDTerminal;
  final bool threeDResultUsable;
  final bool designFullyComplete;
  final String? threeDLastError;
  final String? threeDSourceImage;
  final bool hasPreview;

  const DesignStatusSnapshot({
    required this.designId,
    required this.generationStatus,
    required this.backendGenerationState,
    required this.generationRecordExists,
    required this.generationRequestAccepted,
    required this.generationJobId,
    required this.generationActive,
    required this.generationTerminal,
    required this.twoDResultUsable,
    required this.designResultReady,
    this.generationProgress,
    required this.generationError,
    required this.thumbnailUrl,
    required this.modelUrl,
    required this.threeDStatus,
    required this.backendThreeDState,
    required this.threeDRequestRecorded,
    required this.threeDRequestAccepted,
    required this.threeDJobId,
    required this.threeDActive,
    required this.threeDTerminal,
    required this.threeDResultUsable,
    required this.designFullyComplete,
    required this.threeDLastError,
    required this.threeDSourceImage,
    required this.hasPreview,
  });

  bool get isCompleted =>
      backendGenerationState == BackendGenerationState.completed;

  bool get isProcessing => generationActive;

  bool get isQueued => backendGenerationState == BackendGenerationState.queued;

  bool get isFailed =>
      backendGenerationState == BackendGenerationState.failed ||
      backendGenerationState == BackendGenerationState.cancelled;

  bool get isCancelled =>
      backendGenerationState == BackendGenerationState.cancelled;

  bool get isThreeDReady =>
      backendThreeDState == BackendThreeDState.ready &&
      ((modelUrl ?? '').trim().isNotEmpty);

  bool get isThreeDPending => threeDActive;

  bool get isThreeDFailed =>
      backendThreeDState == BackendThreeDState.failed ||
      backendThreeDState == BackendThreeDState.cancelled;

  factory DesignStatusSnapshot.fromMap(Map<String, dynamic> data) {
    final previewRaw =
        data['thumbnailUrl'] ??
        data['generatedImage'] ??
        data['roomImage_resultUrl'];
    final thumbnailUrl = StorageUrlUtils.normalize(previewRaw?.toString());
    final modelUrl = StorageUrlUtils.normalize(
      (data['modelUrl'] ?? data['storageUrl'])?.toString(),
    );
    final generationStatus = data['generationStatus']?.toString();
    final threeDStatus = data['threeDStatus']?.toString();
    final backendGenerationState = parseBackendGenerationState(
      (data['generationState'] ?? generationStatus)?.toString(),
    );
    final backendThreeDState = parseBackendThreeDState(
      (data['threeDState'] ?? threeDStatus)?.toString(),
    );
    final generationJobId =
        (data['generationJobId'] ?? data['twoDJobId'] ?? data['jobId'])
            ?.toString();
    final threeDJobId = (data['threeDJobId'] ?? data['jobId'])?.toString();
    final generationRecordExists =
        data['generationRecordExists'] == true ||
        data['generationRequestRecorded'] == true ||
        (generationJobId ?? '').trim().isNotEmpty ||
        data['generationRequestedAt'] != null ||
        backendGenerationState != BackendGenerationState.unknown;
    final threeDRequestRecorded =
        data['threeDRequestRecorded'] == true ||
        data['threeDRequestAccepted'] == true ||
        (threeDJobId ?? '').trim().isNotEmpty ||
        data['threeDRequestedAt'] != null ||
        backendThreeDState != BackendThreeDState.unknown;
    final generationActive =
        data['generationActive'] == true ||
        isBackendGenerationActive(backendGenerationState);
    final generationTerminal =
        data['generationTerminal'] == true ||
        isBackendGenerationTerminal(backendGenerationState);
    final threeDActive =
        data['threeDActive'] == true ||
        isBackendThreeDActive(backendThreeDState);
    final threeDTerminal =
        data['threeDTerminal'] == true ||
        isBackendThreeDTerminal(backendThreeDState);
    final twoDResultUsable =
        data['twoDResultUsable'] == true ||
        data['designResultReady'] == true ||
        ((thumbnailUrl ?? '').trim().isNotEmpty &&
            backendGenerationState == BackendGenerationState.completed);
    final designResultReady =
        data['designResultReady'] == true ||
        data['twoDResultUsable'] == true ||
        twoDResultUsable;
    final threeDResultUsable =
        data['threeDResultUsable'] == true ||
        ((modelUrl ?? '').trim().isNotEmpty &&
            backendThreeDState == BackendThreeDState.ready);
    final generationProgressRaw = data['generationProgress'];
    final generationProgress = generationProgressRaw is num
        ? generationProgressRaw.toDouble().clamp(0.0, 1.0)
        : null;
    final designFullyComplete =
        data['designFullyComplete'] == true ||
        (designResultReady &&
            (backendThreeDState == BackendThreeDState.ready ||
                backendThreeDState == BackendThreeDState.failed ||
                backendThreeDState == BackendThreeDState.cancelled ||
                !threeDRequestRecorded));

    return DesignStatusSnapshot(
      designId: (data['designId'] ?? data['id'] ?? '').toString().trim(),
      generationStatus: generationStatus,
      backendGenerationState: backendGenerationState,
      generationRecordExists: generationRecordExists,
      generationRequestAccepted:
          data['generationRequestAccepted'] == true || generationRecordExists,
      generationJobId: generationJobId,
      generationActive: generationActive,
      generationTerminal: generationTerminal,
      twoDResultUsable: twoDResultUsable,
      designResultReady: designResultReady,
      generationProgress: generationProgress,
      generationError: (data['generationError'] ?? data['error'])?.toString(),
      thumbnailUrl: thumbnailUrl,
      modelUrl: modelUrl,
      threeDStatus: threeDStatus,
      backendThreeDState: backendThreeDState,
      threeDRequestRecorded: threeDRequestRecorded,
      threeDRequestAccepted:
          data['threeDRequestAccepted'] == true || threeDRequestRecorded,
      threeDJobId: threeDJobId,
      threeDActive: threeDActive,
      threeDTerminal: threeDTerminal,
      threeDResultUsable: threeDResultUsable,
      designFullyComplete: designFullyComplete,
      threeDLastError: data['threeDLastError']?.toString(),
      threeDSourceImage: data['threeDSourceImage']?.toString(),
      hasPreview:
          (data['hasPreview'] == true) ||
          ((thumbnailUrl ?? '').trim().isNotEmpty),
    );
  }
}

class DesignStatusLookup {
  final DesignStatusSnapshot? snapshot;
  final bool notFound;
  final bool networkUnavailable;
  final bool requestFailed;
  final String? errorMessage;

  const DesignStatusLookup({
    required this.snapshot,
    this.notFound = false,
    this.networkUnavailable = false,
    this.requestFailed = false,
    this.errorMessage,
  });

  bool get isAuthoritativeUnavailable => networkUnavailable || requestFailed;
}

/// Why a designs-list fetch failed (or partially failed).
enum DesignFetchErrorKind { offline, timeout, server, invalidResponse, unknown }

class DesignFetchError {
  final DesignFetchErrorKind kind;
  final String message;

  const DesignFetchError({required this.kind, required this.message});

  @override
  String toString() => '${kind.name}: $message';
}

/// Typed outcome of a designs-list fetch. [designs] is always usable (it may
/// be stale cache), and [error] is non-null when the underlying network fetch
/// failed — so callers can distinguish "user has no designs" from "the fetch
/// failed" instead of both collapsing into an empty list.
class DesignListFetchResult {
  final List<Design> designs;

  /// True when [designs] was served from the in-memory cache (fresh-cache
  /// hit, or stale fallback after a failed refresh).
  final bool fromCache;
  final DesignFetchError? error;

  const DesignListFetchResult({
    required this.designs,
    required this.fromCache,
    this.error,
  });

  bool get isSuccess => error == null;
}

class DesignService {
  DesignService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const int monthlyUsageLimit = atenoFreeUsageLimit;

  // ----- In-memory cache to avoid refetching when switching screens -----
  static List<Design>? _cachedDesigns;
  static DateTime? _cacheTimestamp;
  static String? _cachedUserId;
  // Generous on purpose: anything that actually changes the design list
  // (new scan, rename, delete) already calls clearCache()/forceRefresh
  // explicitly, so this TTL only governs how long casual navigation between
  // screens can go before Home/gallery treat the list as stale and refetch.
  static const Duration _cacheTTL = Duration(minutes: 5);

  /// True when the last network fetch returned fewer designs than requested,
  /// i.e. the cache holds *everything* the server has for this user. Without
  /// this, accounts with fewer designs than a caller's `limit` never counted
  /// as cached (`length >= limit` always failed) and every poll went to the
  /// network.
  static bool _cacheFetchedAll = false;
  static Future<_DesignFetchTaskResult>? _ongoingFetch;
  static int? _ongoingFetchLimit;
  static String? _ongoingFetchUserId;
  static final StreamController<void> _favoriteChanges =
      StreamController<void>.broadcast();

  // ----- Shared cache for fully-hydrated designs (furniture + concepts) -----
  // The list/summary fetch above never includes furniture or generatedConcepts
  // (backend serves those only via /designs/:id — see getAuthoritativeDesign).
  // App-wide (not per-screen) so a prefetch done during app startup or in the
  // background is visible to whichever screen later opens that design.
  static final Map<String, Design> _hydratedDesignCache = {};
  static final Map<String, Future<Design?>> _hydratingDesignRequests = {};

  // ----- Status-lookup coalescing -----
  // Multiple pollers (scan recovery, 3D recovery, result screen, orchestrator)
  // can ask for the same design's status at nearly the same moment. In-flight
  // futures are shared so identical GETs are never sent concurrently, and a
  // just-fetched result is reused for a short window so overlapping pollers
  // ride the same response instead of each hitting the network.
  static final Map<String, Future<DesignStatusLookup>> _statusLookupsInFlight =
      {};
  static final Map<String, _RecentStatusLookup> _recentStatusLookups = {};
  static const Duration _statusLookupReuseWindow = Duration(seconds: 3);

  /// The fully-hydrated design for [designId], if it's already been fetched
  /// (via [getAuthoritativeDesign] or [prefetchDesignDetails]) — null if not
  /// yet warmed, in which case the caller should fall back to fetching it.
  static Design? cachedHydratedDesign(String designId) =>
      _hydratedDesignCache[designId];

  // ----- In-memory image byte cache (thumbnails + product images) -----
  static final Map<String, Uint8List> _imageBytesCache = {};
  static final Map<String, Future<void>> _imageCacheInFlight = {};
  static final RegExp _base64CharsOnly = RegExp(r'^[A-Za-z0-9+/=\s]+$');
  static const bool _enableVerboseUsersMeLogging = false;
  static const bool _enableOperationalLogs = false;
  static const Duration _networkLogCooldown = Duration(seconds: 20);
  static DateTime? _lastNetworkLogAt;
  static final Uint8List _transparentPixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO5sK5QAAAAASUVORK5CYII=',
  );

  static void _log(String message) {
    if (_enableOperationalLogs) {
      debugPrint(message);
    }
  }

  static bool _isModerationBlockedError(Object error) =>
      error is AccountBannedException;

  static bool _isTransientNetworkError(Object error) {
    if (error is SocketException) return true;

    final message = error.toString().toLowerCase();
    return message.contains('socketexception') ||
        message.contains('clientexception') ||
        message.contains('failed host lookup') ||
        message.contains('unable to resolve host') ||
        message.contains('no address associated with hostname') ||
        message.contains('software caused connection abort') ||
        message.contains('connection reset') ||
        message.contains('broken pipe') ||
        message.contains('timed out') ||
        message.contains('network-request-failed');
  }

  static void _logNetworkOnce(String message) {
    final now = DateTime.now();
    final last = _lastNetworkLogAt;
    if (last != null && now.difference(last) < _networkLogCooldown) return;
    _lastNetworkLogAt = now;
    debugPrint(message);
  }

  static bool isTransientNetworkError(Object error) =>
      _isTransientNetworkError(error);

  /// Returns cached bytes for a given image URL (or null).
  static Uint8List? getCachedImageBytes(String? url) =>
      url == null ? null : _imageBytesCache[url];

  /// Quick header check to avoid treating HTML/error payloads as images.
  static bool _looksLikeImage(Uint8List bytes) {
    if (bytes.lengthInBytes < 4) {
      return false;
    }
    // PNG
    if (bytes.lengthInBytes >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // JPEG (FF D8 FF)
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }
    // GIF (GIF8)
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }
    // WebP (RIFF....WEBP)
    if (bytes.lengthInBytes >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    return false;
  }

  /// Returns an [ImageProvider] that prefers a memory-backed image when available.
  /// If the cached bytes don't *look* like an image, the cache entry is dropped
  /// and a network-backed provider is returned instead to avoid decoding errors.
  static ImageProvider getImageProvider(String url) {
    final normalized = StorageUrlUtils.normalize(url)?.trim() ?? url.trim();
    if (normalized.isEmpty ||
        !StorageUrlUtils.isLikelyImageSource(normalized)) {
      return MemoryImage(_transparentPixel);
    }

    final decoded = _decodeBase64Image(normalized);
    if (decoded != null && decoded.isNotEmpty && _looksLikeImage(decoded)) {
      _imageBytesCache[normalized] = decoded;
      return MemoryImage(decoded);
    }

    final bytes = _imageBytesCache[normalized];
    if (bytes != null) {
      if (_looksLikeImage(bytes)) return MemoryImage(bytes);
      // remove invalid bytes so next attempt fetches from network/disk cache
      _log('[DesignService] Dropping invalid cached bytes for $normalized');
      _imageBytesCache.remove(normalized);
    }
    return CachedNetworkImageProvider(normalized);
  }

  static ImageProvider getSizedImageProvider(
    String url, {
    int? cacheWidth,
    int? cacheHeight,
  }) {
    return ResizeImage.resizeIfNeeded(
      cacheWidth,
      cacheHeight,
      getImageProvider(url),
    );
  }

  static Uint8List? _decodeBase64Image(String source) {
    if (source.isEmpty) return null;

    try {
      if (source.startsWith('data:image/')) {
        final idx = source.indexOf('base64,');
        if (idx < 0) return null;
        final payload = source.substring(idx + 7).trim();
        if (payload.isEmpty) return null;
        return base64Decode(payload);
      }

      if (source.startsWith('http://') ||
          source.startsWith('https://') ||
          source.startsWith('gs://')) {
        return null;
      }

      if (source.length < 80 || !_base64CharsOnly.hasMatch(source)) return null;
      final compact = source.replaceAll(RegExp(r'\s+'), '');
      return base64Decode(compact);
    } catch (_) {
      return null;
    }
  }

  /// Convenience helper that precaches the thumbnail and all furniture images
  /// for a design so they appear instantly on the next screen.
  static Future<void> _precacheSafe(
    BuildContext context,
    String url, {
    int? cacheWidth,
    int? cacheHeight,
  }) {
    return precacheImage(
      getSizedImageProvider(
        url,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
      ),
      context,
      onError: (Object error, StackTrace? stackTrace) {
        _log('[DesignService] Precache failed for $url: $error');
      },
    );
  }

  /// Precaches a design's thumbnail/concept/furniture images and returns once
  /// they're decoded (or [timeout] elapses, whichever is first) so callers
  /// can await it right before navigating to a screen that renders them —
  /// without risking a hang if the network stalls.
  static Future<void> precacheDesignImages(
    BuildContext context, {
    String? thumbnailUrl,
    List<FurnitureItem>? furniture,
    Design? design,
    int maxFurnitureImages = 0,
    List<String?>? conceptImageUrls,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final futures = <Future<void>>[];
    final thumb = thumbnailUrl ?? design?.thumbnailUrl;
    if (StorageUrlUtils.isLikelyImageSource(thumb)) {
      futures.add(_precacheSafe(context, thumb!, cacheWidth: 1280));
    }
    if (conceptImageUrls != null) {
      for (final url in conceptImageUrls) {
        if (StorageUrlUtils.isLikelyImageSource(url)) {
          futures.add(_precacheSafe(context, url!, cacheWidth: 720));
        }
      }
    }
    if (maxFurnitureImages > 0 && furniture != null) {
      for (final f in furniture.take(maxFurnitureImages)) {
        if (StorageUrlUtils.isLikelyImageSource(f.imageUrl)) {
          futures.add(
            _precacheSafe(
              context,
              f.imageUrl!,
              cacheWidth: 256,
              cacheHeight: 256,
            ),
          );
        }
      }
    }
    if (maxFurnitureImages > 0 && design != null) {
      for (final f in design.furniture.take(maxFurnitureImages)) {
        if (StorageUrlUtils.isLikelyImageSource(f.imageUrl)) {
          futures.add(
            _precacheSafe(
              context,
              f.imageUrl!,
              cacheWidth: 256,
              cacheHeight: 256,
            ),
          );
        }
      }
    }
    if (futures.isEmpty) return;
    await Future.wait(futures).timeout(timeout, onTimeout: () => const []);
  }

  /// Ensures recent-design thumbnails are in memory before rendering cards.
  static Future<void> preloadDesignThumbnails(
    List<Design> designs, {
    int maxCount = 2,
  }) async {
    final futures = <Future<void>>[];
    for (final design in designs.take(maxCount)) {
      final thumb = design.thumbnailUrl;
      if (StorageUrlUtils.isLikelyImageSource(thumb)) {
        futures.add(_ensureImageCached(thumb!));
      }
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  static Future<void> _ensureImageCached(String url) async {
    final normalized = StorageUrlUtils.normalize(url);
    if (normalized == null || normalized.isEmpty) return;
    if (!StorageUrlUtils.isLikelyImageSource(normalized)) return;
    if (_imageBytesCache.containsKey(normalized)) return;

    final inFlight = _imageCacheInFlight[normalized];
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final task = _cacheImageBytes(normalized);
    _imageCacheInFlight[normalized] = task;
    try {
      await task;
    } finally {
      _imageCacheInFlight.remove(normalized);
    }
  }

  static Future<void> _cacheImageBytes(String normalized) async {
    try {
      Uint8List? bytes;

      // Handle data: URLs (base64) quickly
      if (normalized.startsWith('data:')) {
        final idx = normalized.indexOf('base64,');
        if (idx >= 0) {
          final b64 = normalized.substring(idx + 7);
          bytes = base64Decode(b64);
        }
      } else {
        final uri = Uri.tryParse(normalized);
        if (uri == null) return;
        final resp = await http.get(uri).timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          bytes = resp.bodyBytes;
        } else {
          _log('[DesignService] HTTP ${resp.statusCode} for $normalized');
          return;
        }
      }

      if (bytes == null || bytes.isEmpty) return;

      // Quick header check before attempting to decode
      if (!_looksLikeImage(bytes)) {
        _log(
          '[DesignService] Fetched bytes do not match known image headers for $normalized',
        );
        return;
      }

      // Try to decode to ensure the bytes are a valid image — this prevents
      // MemoryImage from later throwing "Invalid image data" during precache.
      try {
        await ui.instantiateImageCodec(bytes);
        _imageBytesCache[normalized] = bytes;
        _log(
          '[DesignService] Cached image bytes for $normalized (size=${bytes.lengthInBytes})',
        );
      } catch (e) {
        _log('[DesignService] Image decode failed for $normalized: $e');
      }
    } catch (e) {
      _log('[DesignService] Failed to cache image $normalized: $e');
    }
  }

  /// Get the current user's designs subcollection reference
  static CollectionReference<Map<String, dynamic>>?
  _getUserDesignsCollection() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _log('[DesignService] No authenticated user');
      return null;
    }
    return _db.collection('users').doc(user.uid).collection('designs');
  }

  static User _requireSignedInUser() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in');
    }
    return user;
  }

  static void _logLargePayload(String label, String payload) {
    if (!_enableVerboseUsersMeLogging) return;
    debugPrint('$label (len=${payload.length})');
    const chunkSize = 1200;
    if (payload.isEmpty) return;
    for (var i = 0; i < payload.length; i += chunkSize) {
      final end = (i + chunkSize < payload.length)
          ? i + chunkSize
          : payload.length;
      debugPrint(
        '$label [${i ~/ chunkSize + 1}]: ${payload.substring(i, end)}',
      );
    }
  }

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }

  static List<Design> _sortByNewestStable(List<Design> designs) {
    if (designs.length < 2) return designs;
    final indexed = designs.asMap().entries.toList();
    indexed.sort((a, b) {
      final cmp = b.value.createdAt.compareTo(a.value.createdAt);
      if (cmp != 0) return cmp;
      // Preserve original order when timestamps are equal/missing.
      return a.key.compareTo(b.key);
    });
    return indexed.map((entry) => entry.value).toList(growable: false);
  }

  static List<Design> _extractDesignsFromUsersMe(Map<String, dynamic> payload) {
    final user = _asMap(payload['user']);
    final data = _asMap(payload['data']);
    final nestedUser = _asMap(data?['user']);

    final designsRaw =
        user?['designs'] ??
        nestedUser?['designs'] ??
        data?['designs'] ??
        payload['designs'];

    final normalizedItems = <dynamic>[];
    if (designsRaw is List) {
      normalizedItems.addAll(designsRaw);
    } else if (designsRaw is Map) {
      if (designsRaw['designs'] is List) {
        normalizedItems.addAll(designsRaw['designs'] as List);
      } else if (designsRaw['items'] is List) {
        normalizedItems.addAll(designsRaw['items'] as List);
      } else if (designsRaw.isNotEmpty) {
        normalizedItems.add(Map<String, dynamic>.from(designsRaw));
      }
    }

    if (normalizedItems.isEmpty) {
      return const [];
    }

    final designs = <Design>[];
    for (final item in normalizedItems) {
      if (item is Map<String, dynamic>) {
        designs.add(Design.fromMap(item));
      } else if (item is Map) {
        designs.add(Design.fromMap(Map<String, dynamic>.from(item)));
      }
    }

    final sortedDesigns = _sortByNewestStable(designs);
    if (normalizedItems.isNotEmpty && normalizedItems.first is Map) {
      final first = Map<String, dynamic>.from(normalizedItems.first as Map);
      _log(
        '[DesignService] First raw candidates: '
        'modelUrl=${first['modelUrl']} '
        'storageUrl=${first['storageUrl']} '
        'storageURL=${first['storageURL']} '
        'spzUrl=${first['spzUrl']} '
        'spz_url=${first['spz_url']}',
      );
    }
    final withModel = sortedDesigns
        .where((d) => (d.modelUrl ?? '').isNotEmpty)
        .length;
    _log(
      '[DesignService] Parsed designs from /users/me: total=${sortedDesigns.length} '
      'withModel=$withModel withoutModel=${sortedDesigns.length - withModel}',
    );
    if (sortedDesigns.isNotEmpty) {
      _log(
        '[DesignService] First design id=${sortedDesigns.first.id} model=${sortedDesigns.first.modelUrl ?? 'null'}',
      );
    }
    if (_enableVerboseUsersMeLogging) {
      if (normalizedItems.isNotEmpty) {
        final first = normalizedItems.first;
        if (first is Map) {
          debugPrint(
            '[DesignService] First design keys: ${Map<String, dynamic>.from(first).keys.toList()}',
          );
        } else {
          debugPrint(
            '[DesignService] First design raw type: ${first.runtimeType}',
          );
        }
      }
    }
    return sortedDesigns;
  }

  static bool _looksLikeMissingCreatedAt(DateTime value) {
    return value.millisecondsSinceEpoch <= 0;
  }

  static List<Design> _mergeMissingFieldsFromFallback({
    required List<Design> primary,
    required List<Design> fallback,
  }) {
    if (primary.isEmpty || fallback.isEmpty) return primary;
    final byId = <String, Design>{
      for (final d in fallback)
        if (d.id.isNotEmpty) d.id: d,
    };

    var mergedModel = 0;
    var mergedCreatedAt = 0;

    final out = primary.map((d) {
      final fromFallback = byId[d.id];
      if (fromFallback == null) return d;

      final shouldMergeModel =
          (d.modelUrl ?? '').isEmpty &&
          (fromFallback.modelUrl ?? '').isNotEmpty;
      final shouldMergeCreatedAt =
          _looksLikeMissingCreatedAt(d.createdAt) &&
          !_looksLikeMissingCreatedAt(fromFallback.createdAt);

      if (!shouldMergeModel && !shouldMergeCreatedAt) {
        return d;
      }

      if (shouldMergeModel) mergedModel += 1;
      if (shouldMergeCreatedAt) mergedCreatedAt += 1;

      return d.copyWith(
        modelUrl: shouldMergeModel ? fromFallback.modelUrl : null,
        createdAt: shouldMergeCreatedAt ? fromFallback.createdAt : null,
      );
    }).toList();

    _log(
      '[DesignService] Merged fields from Firestore: '
      'modelUrl=$mergedModel createdAt=$mergedCreatedAt',
    );
    return out;
  }

  static Future<List<Design>> _fetchUserDesignsFromApi(int limit) async {
    final user = _requireSignedInUser();
    final uri = Uri.parse(
      ApiConfig.endpoint('/designs'),
    ).replace(queryParameters: {'limit': '$limit', 'summary': 'true'});

    _log('[DesignService] GET $uri');
    final response = await AuthenticatedApiClient.requestJson(
      method: 'GET',
      uri: uri,
      user: user,
      moderationSource: 'design_service_designs_summary',
    );

    if (!response.isSuccess) {
      throw ApiException(
        'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    _logLargePayload('[DesignService] /designs raw response', response.body);

    final payload = response.json;
    if (payload == null) {
      return const [];
    }
    if (response.hasErrorEnvelope) {
      throw ApiException(
        response.envelopeErrorMessage ?? 'Unknown error',
        statusCode: response.statusCode,
        code: response.envelopeErrorCode,
      );
    }

    return _extractDesignsFromUsersMe(payload);
  }

  static Future<List<Design>> fetchFavoriteDesigns({int limit = 100}) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(
        ApiConfig.endpoint('/designs/favorites'),
      ).replace(queryParameters: {'limit': '$limit', 'summary': 'true'});

      _log('[DesignService] GET $uri');
      final response = await AuthenticatedApiClient.requestJson(
        method: 'GET',
        uri: uri,
        user: user,
        moderationSource: 'design_service_favorite_designs',
      );

      if (!response.isSuccess) {
        debugPrint(
          '[DesignService] Favorite fetch failed: HTTP ${response.statusCode} ${response.body}',
        );
        return const [];
      }

      final payload = response.json;
      if (payload == null) return const [];

      if (response.hasErrorEnvelope) {
        debugPrint(
          '[DesignService] Favorite fetch failed: ${response.envelopeErrorMessage ?? 'Unknown error'}',
        );
        return const [];
      }

      return _extractDesignsFromUsersMe(payload)
          .map((design) => design.copyWith(isFavorite: true))
          .toList(growable: false);
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      debugPrint('[DesignService] Error fetching favorites: $e');
      return const [];
    }
  }

  static Future<List<Design>> _fetchUserDesignsFromFirestore(int limit) async {
    final collection = _getUserDesignsCollection();
    if (collection == null) return [];

    final snapshot = await collection
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();

    if (snapshot.docs.isNotEmpty) {
      final firstData = snapshot.docs.first.data();
      _log(
        '[DesignService] Firestore first raw candidates: '
        'modelUrl=${firstData['modelUrl']} '
        'storageUrl=${firstData['storageUrl']} '
        'storageURL=${firstData['storageURL']} '
        'spzUrl=${firstData['spzUrl']} '
        'spz_url=${firstData['spz_url']}',
      );
    }

    return snapshot.docs.map((doc) {
      try {
        return Design.fromFirestore(doc);
      } catch (e) {
        debugPrint('[DesignService] Error parsing design ${doc.id}: $e');
        return Design(
          id: doc.id,
          roomType: 'Unknown',
          style: 'Unknown',
          budget: 'Low',
          createdAt: DateTime.now(),
        );
      }
    }).toList();
  }

  /// Whether we have cached designs available for instant display.
  static bool get hasCachedDesigns =>
      cachedDesigns != null && cachedDesigns!.isNotEmpty;

  /// Returns the last cached designs (possibly stale) for instant display
  /// while a fresh fetch is in progress. Returns `null` when no cache exists.
  static List<Design>? get cachedDesigns {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUserId != currentUid) {
      return null;
    }
    return _cachedDesigns;
  }

  static bool hasFreshCache({int minItems = 1}) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUserId != currentUid) {
      return false;
    }
    final cached = _cachedDesigns;
    final cacheTimestamp = _cacheTimestamp;
    if (cached == null || cacheTimestamp == null) {
      return false;
    }
    if (cached.length < minItems) {
      return false;
    }
    return DateTime.now().difference(cacheTimestamp) < _cacheTTL;
  }

  /// Seeds the in-memory cache from an external source (e.g. /home/initial).
  /// Pass [fetchedAll] when the caller knows the list is the user's complete
  /// set of designs, so any requested limit can be served from cache.
  static void setCache(List<Design> designs, {bool fetchedAll = false}) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) {
      clearCache(hard: true);
      return;
    }
    _cachedDesigns = List<Design>.from(designs);
    _cacheTimestamp = DateTime.now();
    _cachedUserId = currentUid;
    _cacheFetchedAll = fetchedAll;
  }

  /// Applies [update] to the cached copies of [designId] (list cache and
  /// hydrated-design cache) without invalidating anything — used after
  /// mutations whose outcome the client already knows (favorite, rename),
  /// so a single toggle no longer forces a full list refetch.
  static void _patchCachedDesign(
    String designId,
    Design Function(Design design) update,
  ) {
    final cached = _cachedDesigns;
    if (cached != null) {
      final index = cached.indexWhere((design) => design.id == designId);
      if (index != -1) {
        final updated = List<Design>.from(cached);
        updated[index] = update(updated[index]);
        _cachedDesigns = updated;
      }
    }
    final hydrated = _hydratedDesignCache[designId];
    if (hydrated != null) {
      _hydratedDesignCache[designId] = update(hydrated);
    }
  }

  /// Drops [designId] from every cache (after a delete).
  static void _removeCachedDesign(String designId) {
    final cached = _cachedDesigns;
    if (cached != null) {
      _cachedDesigns = cached
          .where((design) => design.id != designId)
          .toList(growable: false);
    }
    _hydratedDesignCache.remove(designId);
    _hydratingDesignRequests.remove(designId);
    _recentStatusLookups.remove(designId);
  }

  static void cacheImageBytes(String url, Uint8List bytes) {
    final normalized = StorageUrlUtils.normalize(url)?.trim() ?? url.trim();
    if (normalized.isEmpty || !_looksLikeImage(bytes)) return;
    _imageBytesCache[normalized] = bytes;
  }

  static void evictImageBytes(String? url) {
    final normalized = StorageUrlUtils.normalize(url);
    if (normalized == null || normalized.isEmpty) return;
    _imageBytesCache.remove(normalized);
  }

  static Future<void> precacheImageSource(
    BuildContext context,
    String? url, {
    int? cacheWidth,
    int? cacheHeight,
  }) async {
    if (!StorageUrlUtils.isLikelyImageSource(url)) return;
    await precacheImage(
      getSizedImageProvider(
        url!,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
      ),
      context,
      onError: (Object error, StackTrace? stackTrace) {
        _log('[DesignService] Precache failed for $url: $error');
      },
    );
  }

  static Future<void> precacheDesignThumbnailsInContext(
    BuildContext context,
    List<Design> designs, {
    int maxCount = 2,
    int cacheWidth = 440,
  }) async {
    final futures = <Future<void>>[];
    for (final design in designs.take(maxCount)) {
      final thumb = design.thumbnailUrl;
      if (!StorageUrlUtils.isLikelyImageSource(thumb)) continue;
      futures.add(precacheImageSource(context, thumb, cacheWidth: cacheWidth));
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  /// Invalidates the cache timestamp so the next fetch goes to the network,
  /// but keeps stale data around so the UI can display it while refreshing.
  /// Pass `hard: true` to also wipe the stale data (e.g. on sign-out).
  static void clearCache({bool hard = false}) {
    _cacheTimestamp = null;
    _cacheFetchedAll = false;
    if (hard) {
      _cachedDesigns = null;
      _cachedUserId = null;
      _imageBytesCache.clear();
      _hydratedDesignCache.clear();
      _hydratingDesignRequests.clear();
      _recentStatusLookups.clear();
    }
  }

  static void invalidateStatusLookup(String designId) {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    _recentStatusLookups.remove(trimmedDesignId);
  }

  /// Fetch all designs for the current user, ordered by creation date (newest first)
  ///
  /// Uses an in-memory cache (default TTL: ${_cacheTTL.inMinutes}m). Pass
  /// `forceRefresh: true` to bypass the cache and refetch from network.
  ///
  /// Legacy wrapper around [fetchUserDesignsDetailed] that keeps the old
  /// list-only contract for existing call sites. On failure this returns the
  /// last cached designs when available (previously: always an empty list);
  /// callers that need to distinguish "no designs" from "fetch failed" should
  /// use the detailed variant.
  static Future<List<Design>> fetchUserDesigns({
    int limit = 10,
    bool forceRefresh = false,
    bool allowFirestoreFallback = false,
  }) async {
    final result = await fetchUserDesignsDetailed(
      limit: limit,
      forceRefresh: forceRefresh,
      allowFirestoreFallback: allowFirestoreFallback,
    );
    return result.designs;
  }

  /// Like [fetchUserDesigns] but never hides failures: the result carries a
  /// typed [DesignFetchError] alongside whatever data could still be served
  /// (stale cache, Firestore fallback, or empty).
  static Future<DesignListFetchResult> fetchUserDesignsDetailed({
    int limit = 10,
    bool forceRefresh = false,
    bool allowFirestoreFallback = false,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _log('[DesignService] No authenticated user');
        return const DesignListFetchResult(designs: [], fromCache: false);
      }

      // Serve from cache when fresh and it contains enough items — or when
      // the cache is known to hold everything the server has, which makes
      // any requested limit satisfiable.
      final cacheAge = _cacheTimestamp == null
          ? null
          : DateTime.now().difference(_cacheTimestamp!);
      if (!forceRefresh &&
          _cachedDesigns != null &&
          _cachedUserId == user.uid &&
          cacheAge != null &&
          cacheAge < _cacheTTL &&
          (_cachedDesigns!.length >= limit || _cacheFetchedAll)) {
        _log(
          '[DesignService] Returning cached designs (age: ${cacheAge.inSeconds}s)',
        );
        return DesignListFetchResult(
          designs: _cachedDesigns!.take(limit).toList(),
          fromCache: true,
        );
      }

      // Coalesce concurrent fetches
      if (_ongoingFetch != null && _ongoingFetchUserId == user.uid) {
        _log('[DesignService] Awaiting ongoing fetch');
        final result = await _ongoingFetch!;
        final designs = result.designs;
        if ((_ongoingFetchLimit ?? 0) >= limit ||
            designs.length >= limit ||
            _cacheFetchedAll) {
          return DesignListFetchResult(
            designs: designs.take(limit).toList(),
            fromCache: result.fromCache,
            error: result.error,
          );
        }
      }

      final task = () async {
        _log('[DesignService] Fetching user designs (limit: $limit) — network');
        List<Design> designs;
        // Whether the server has no more designs than were returned, i.e.
        // the cache will hold the user's complete list.
        var fetchedAll = false;
        // When the network fails and we fall back to the existing cache, do
        // not re-stamp the cache timestamp below — the data isn't fresh.
        var servedFromCache = false;
        DesignFetchError? recoveredError;
        try {
          designs = await _fetchUserDesignsFromApi(limit);
          fetchedAll = designs.length < limit;
          _log(
            '[DesignService] Loaded ${designs.length} designs from /designs',
          );
        } catch (e) {
          if (_isTransientNetworkError(e)) {
            _logNetworkOnce(
              '[DesignService] Network unavailable while loading /designs. '
              'Using cache without Firestore fallback.',
            );
            if (_cachedDesigns != null && _cachedUserId == user.uid) {
              designs = List<Design>.from(_cachedDesigns!);
              servedFromCache = true;
              recoveredError = _classifyFetchError(e);
            } else {
              rethrow;
            }
          } else {
            if (!allowFirestoreFallback) {
              rethrow;
            }
            _log(
              '[DesignService] /designs fetch failed, falling back to Firestore: $e',
            );
            designs = await _fetchUserDesignsFromFirestore(limit);
            fetchedAll = designs.length < limit;
            recoveredError = _classifyFetchError(e);
          }
        }

        final missingModelCount = designs
            .where((d) => (d.modelUrl ?? '').isEmpty)
            .length;
        final missingCreatedAtCount = designs
            .where((d) => _looksLikeMissingCreatedAt(d.createdAt))
            .length;
        final shouldMergeFromFirestore =
            allowFirestoreFallback &&
            designs.isNotEmpty &&
            (missingModelCount > 0 || missingCreatedAtCount > 0);
        if (shouldMergeFromFirestore) {
          _log(
            '[DesignService] /designs returned incomplete fields; '
            'attempting Firestore merge fallback '
            '(missingModel=$missingModelCount missingCreatedAt=$missingCreatedAtCount)',
          );
          try {
            final firestoreDesigns = await _fetchUserDesignsFromFirestore(
              limit,
            );
            designs = _mergeMissingFieldsFromFallback(
              primary: designs,
              fallback: firestoreDesigns,
            );
          } catch (e) {
            if (_isTransientNetworkError(e)) {
              _logNetworkOnce(
                '[DesignService] Skipping Firestore merge while network is unavailable.',
              );
            } else {
              rethrow;
            }
          }
        }

        designs = _sortByNewestStable(designs);

        final availability = designs
            .map(
              (d) => '${d.id}:${(d.modelUrl ?? '').isEmpty ? 'no3d' : 'has3d'}',
            )
            .join(', ');
        _log('[DesignService] Design model availability => $availability');

        // Update cache (store the full fetched list). Skipped when we only
        // re-served the existing cache, so its timestamp keeps reflecting
        // the last real network success.
        if (!servedFromCache &&
            FirebaseAuth.instance.currentUser?.uid == user.uid) {
          _cachedDesigns = designs;
          _cacheTimestamp = DateTime.now();
          _cachedUserId = user.uid;
          _cacheFetchedAll = fetchedAll;
        }

        return _DesignFetchTaskResult(
          designs: designs,
          fromCache: servedFromCache,
          error: recoveredError,
        );
      }();
      _ongoingFetch = task;
      _ongoingFetchLimit = limit;
      _ongoingFetchUserId = user.uid;

      try {
        final fetched = await task;
        return DesignListFetchResult(
          designs: fetched.designs.take(limit).toList(),
          fromCache: fetched.fromCache,
          error: fetched.error,
        );
      } finally {
        if (identical(_ongoingFetch, task)) {
          _ongoingFetch = null;
          _ongoingFetchLimit = null;
          _ongoingFetchUserId = null;
        }
      }
    } catch (e, stackTrace) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      debugPrint('[DesignService] Error fetching designs: $e');
      debugPrint('[DesignService] Stack trace: $stackTrace');
      // Surface the failure instead of masking it as an empty account; keep
      // serving the last cached list when one exists.
      final cached = cachedDesigns;
      return DesignListFetchResult(
        designs: cached == null
            ? const <Design>[]
            : cached.take(limit).toList(),
        fromCache: cached != null,
        error: _classifyFetchError(e),
      );
    }
  }

  static DesignFetchError _classifyFetchError(Object error) {
    if (error is TimeoutException) {
      return DesignFetchError(
        kind: DesignFetchErrorKind.timeout,
        message: error.toString(),
      );
    }
    if (_isTransientNetworkError(error)) {
      return DesignFetchError(
        kind: DesignFetchErrorKind.offline,
        message: error.toString(),
      );
    }
    if (error is ApiException) {
      final status = error.statusCode ?? 0;
      return DesignFetchError(
        kind: status >= 500
            ? DesignFetchErrorKind.server
            : DesignFetchErrorKind.unknown,
        message: error.message,
      );
    }
    if (error is FormatException) {
      return DesignFetchError(
        kind: DesignFetchErrorKind.invalidResponse,
        message: error.message,
      );
    }
    return DesignFetchError(
      kind: DesignFetchErrorKind.unknown,
      message: error.toString(),
    );
  }

  /// Save a new design to Firestore
  static Future<String?> saveDesign({
    required String roomType,
    required String style,
    required String budget,
    String? modelUrl,
    List<Map<String, dynamic>> furniture = const [],
    String? thumbnailUrl,
  }) async {
    try {
      final collection = _getUserDesignsCollection();
      if (collection == null) {
        _log('[DesignService] Cannot save: no user');
        return null;
      }

      final designData = {
        'roomType': roomType,
        'style': style,
        'budget': budget,
        'modelUrl': modelUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'furniture': furniture,
        'thumbnailUrl': thumbnailUrl,
      };

      _log('[DesignService] Saving design: ${designData.keys.toList()}');
      final docRef = await collection.add(designData);
      _log('[DesignService] Design saved with ID: ${docRef.id}');

      // Invalidate cache so callers see the new design on next fetch.
      clearCache();

      return docRef.id;
    } catch (e, stackTrace) {
      debugPrint('[DesignService] Error saving design: $e');
      debugPrint('[DesignService] Stack trace: $stackTrace');
      return null;
    }
  }

  /// Get a single design by ID
  static Future<Design?> getDesign(String designId) async {
    try {
      final collection = _getUserDesignsCollection();
      if (collection == null) return null;

      final doc = await collection.doc(designId).get();
      if (!doc.exists) {
        _log('[DesignService] Design $designId not found');
        return null;
      }

      return Design.fromFirestore(doc);
    } catch (e) {
      debugPrint('[DesignService] Error fetching design $designId: $e');
      return null;
    }
  }

  static Future<Design?> getAuthoritativeDesign(String designId) async {
    // A design fetched while still mid-generation is missing fields the
    // backend only fills in once it finishes (thumbnail, furniture, source
    // image...). Caching that snapshot forever meant later callers — even
    // right after generation completed — kept getting served the stale,
    // empty version instead of ever re-fetching. Only cache once the
    // backend reports the design isn't actively processing anymore.
    final cached = _hydratedDesignCache[designId];
    if (cached != null && !cached.isGenerationProcessing) return cached;

    final ongoing = _hydratingDesignRequests[designId];
    if (ongoing != null) return ongoing;

    final request = _fetchAuthoritativeDesign(designId);
    _hydratingDesignRequests[designId] = request;
    try {
      final design = await request;
      if (design != null && !design.isGenerationProcessing) {
        _hydratedDesignCache[designId] = design;
      }
      return design;
    } finally {
      if (identical(_hydratingDesignRequests[designId], request)) {
        _hydratingDesignRequests.remove(designId);
      }
    }
  }

  static Future<Design?> _fetchAuthoritativeDesign(String designId) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId'));
      final response = await AuthenticatedApiClient.requestJson(
        method: 'GET',
        uri: uri,
        user: user,
        moderationSource: 'design_service_get_design',
      );

      if (response.statusCode == 404) {
        return null;
      }
      if (!response.isSuccess) {
        throw ApiException(
          'HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      final payload = response.json;
      if (payload == null) {
        return null;
      }

      final designPayload = payload['design'];
      if (designPayload is Map<String, dynamic>) {
        return Design.fromMap(designPayload);
      }
      if (designPayload is Map) {
        return Design.fromMap(Map<String, dynamic>.from(designPayload));
      }
      return null;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      if (_isTransientNetworkError(e)) {
        _logNetworkOnce(
          '[DesignService] Network unavailable while fetching authoritative design.',
        );
        return null;
      }
      debugPrint(
        '[DesignService] Error fetching authoritative design $designId: $e',
      );
      return null;
    }
  }

  /// Warms [cachedHydratedDesign] for multiple designs at once — used to
  /// prefetch the most recent designs during app startup (and the rest in
  /// the background once Home is interactive) so opening one later is
  /// instant instead of triggering an on-tap fetch in DesignResultScreen.
  /// Skips ids already cached. Errors from individual fetches are swallowed
  /// (same as getAuthoritativeDesign) — a failed prefetch just means that
  /// design falls back to its normal on-demand fetch later.
  static Future<void> prefetchDesignDetails(
    List<String> designIds, {
    Duration? timeout,
  }) async {
    final futures = <Future<void>>[];
    for (final id in designIds) {
      if (id.trim().isEmpty || _hydratedDesignCache.containsKey(id)) continue;
      var future = getAuthoritativeDesign(id);
      if (timeout != null) {
        future = future.timeout(timeout, onTimeout: () => null);
      }
      futures.add(future.then((_) {}));
    }
    if (futures.isEmpty) return;
    await Future.wait(futures);
  }

  /// Fetches the backend status for [designId].
  ///
  /// Concurrent callers share one in-flight request, and a result fetched
  /// within the last [_statusLookupReuseWindow] is reused (pass
  /// `allowRecent: false` to force a fresh fetch) — so the several polling
  /// loops that track the same design never issue duplicate GETs.
  static Future<DesignStatusLookup> getDesignStatusLookup(
    String designId, {
    bool allowRecent = true,
  }) {
    final trimmedDesignId = designId.trim();

    if (allowRecent) {
      final recent = _recentStatusLookups[trimmedDesignId];
      if (recent != null &&
          DateTime.now().difference(recent.fetchedAt) <
              _statusLookupReuseWindow) {
        return Future.value(recent.lookup);
      }
    }

    final inFlight = _statusLookupsInFlight[trimmedDesignId];
    if (inFlight != null) {
      return inFlight;
    }

    final request = _fetchDesignStatusLookup(trimmedDesignId).then((lookup) {
      if (_canReuseStatusLookup(lookup)) {
        _recentStatusLookups[trimmedDesignId] = _RecentStatusLookup(
          lookup: lookup,
          fetchedAt: DateTime.now(),
        );
      } else {
        _recentStatusLookups.remove(trimmedDesignId);
      }
      return lookup;
    });
    _statusLookupsInFlight[trimmedDesignId] = request;
    return request.whenComplete(() {
      if (identical(_statusLookupsInFlight[trimmedDesignId], request)) {
        _statusLookupsInFlight.remove(trimmedDesignId);
      }
    });
  }

  static Future<DesignStatusLookup> _fetchDesignStatusLookup(
    String designId,
  ) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId'));
      debugPrint('[DesignService] getDesignStatusLookup → GET $uri');
      final sw = Stopwatch()..start();
      final response = await AuthenticatedApiClient.requestJson(
        method: 'GET',
        uri: uri,
        user: user,
        moderationSource: 'design_service_status',
      );
      debugPrint(
        '[DesignService] getDesignStatusLookup ← ${response.statusCode} in ${sw.elapsedMilliseconds}ms',
      );

      if (response.statusCode == 404) {
        return const DesignStatusLookup(snapshot: null, notFound: true);
      }

      if (!response.isSuccess) {
        throw ApiException(
          'HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      final outer = response.json;
      if (outer == null) {
        return const DesignStatusLookup(
          snapshot: null,
          requestFailed: true,
          errorMessage: 'Invalid status response payload.',
        );
      }
      // /designs/:id returns { success, design: {...} }; extract the inner object
      final inner = outer['design'];
      final payload = inner is Map ? Map<String, dynamic>.from(inner) : outer;
      // Promote generatedImage from generatedConcepts[0] if not already flat
      if (!payload.containsKey('generatedImage')) {
        final concepts = payload['generatedConcepts'];
        if (concepts is List && concepts.isNotEmpty) {
          final first = concepts.first;
          if (first is Map && first['generatedImage'] != null) {
            payload['generatedImage'] = first['generatedImage'];
          }
        }
      }
      return DesignStatusLookup(
        snapshot: DesignStatusSnapshot.fromMap(payload),
      );
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      if (_isTransientNetworkError(e)) {
        _logNetworkOnce(
          '[DesignService] Network unavailable while fetching design status.',
        );
        return const DesignStatusLookup(
          snapshot: null,
          networkUnavailable: true,
        );
      }
      if (e.toString().contains('HTTP 404')) {
        return const DesignStatusLookup(snapshot: null, notFound: true);
      }
      debugPrint('[DesignService] Error fetching design status $designId: $e');
      return DesignStatusLookup(
        snapshot: null,
        requestFailed: true,
        errorMessage: e.toString(),
      );
    }
  }

  static Future<DesignStatusSnapshot?> getDesignStatus(String designId) async {
    final lookup = await getDesignStatusLookup(designId);
    return lookup.snapshot;
  }

  static bool _canReuseStatusLookup(DesignStatusLookup lookup) {
    if (lookup.notFound || lookup.isAuthoritativeUnavailable) return false;
    final snapshot = lookup.snapshot;
    if (snapshot == null) return false;
    return !snapshot.generationTerminal && !snapshot.threeDTerminal;
  }

  static Future<String?> reserveDesignGeneration({
    required String designId,
    String? roomType,
    String? designStyle,
    Object? budget,
    String? aspectRatio,
    String? resolution,
    String? scaleOfChange,
  }) async {
    try {
      invalidateStatusLookup(designId);
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/reserve-generation'));
      final requestBody = <String, dynamic>{
        'designId': designId,
        'budget': budget,
      };
      if (roomType != null) requestBody['roomType'] = roomType;
      if (designStyle != null) requestBody['designStyle'] = designStyle;
      if (aspectRatio != null) requestBody['aspectRatio'] = aspectRatio;
      if (resolution != null) requestBody['resolution'] = resolution;
      if (scaleOfChange != null) requestBody['scaleOfChange'] = scaleOfChange;
      final response = await AuthenticatedApiClient.requestJson(
        method: 'POST',
        uri: uri,
        user: user,
        body: jsonEncode(requestBody),
        moderationSource: 'design_service_reserve',
      );

      if (response.statusCode == 409) {
        return designId;
      }
      if (!response.isSuccess) {
        throw ApiException(
          'HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      final payload = response.json;
      if (payload == null) return designId;
      return (payload['designId'] ?? designId).toString();
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      if (_isTransientNetworkError(e)) {
        _logNetworkOnce(
          '[DesignService] Network unavailable while reserving design generation.',
        );
      } else {
        debugPrint(
          '[DesignService] Error reserving design generation $designId: $e',
        );
      }
      return null;
    }
  }

  static Future<bool> cancelDesignGeneration(
    String designId, {
    String reason = 'Cancelled by user.',
    String? scope,
  }) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId/cancel'));
      final requestBody = <String, dynamic>{'reason': reason};
      if (scope != null && scope.trim().isNotEmpty) {
        requestBody['scope'] = scope.trim();
      }
      final response = await AuthenticatedApiClient.requestJson(
        method: 'POST',
        uri: uri,
        user: user,
        body: jsonEncode(requestBody),
        moderationSource: 'design_service_cancel',
      );

      // Idempotent no-op case: completed designs can't be cancelled.
      if (response.statusCode == 409) {
        return false;
      }
      if (!response.isSuccess) {
        throw ApiException(
          'HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      // The backend responds 200 even when there was nothing to cancel
      // (missing design record, or scope didn't match any pending job),
      // signalling that via `notFound`/`noop` in the body rather than a
      // 404 status code.
      final decoded = response.json ?? const <String, dynamic>{};
      if (decoded['notFound'] == true || decoded['noop'] == true) {
        return false;
      }

      // A recently cached status lookup would still say "processing".
      _recentStatusLookups.remove(designId.trim());
      clearCache();
      return true;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      if (_isTransientNetworkError(e)) {
        _logNetworkOnce(
          '[DesignService] Network unavailable while cancelling design generation.',
        );
        return false;
      }
      rethrow;
    }
  }

  static Stream<Design?> watchDesign(String designId) {
    final collection = _getUserDesignsCollection();
    if (collection == null) return Stream.value(null);

    return collection.doc(designId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Design.fromFirestore(doc);
    });
  }

  /// Delete a design
  static Future<bool> deleteDesign(String designId) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId'));

      final response = await AuthenticatedApiClient.requestJson(
        method: 'DELETE',
        uri: uri,
        user: user,
        moderationSource: 'design_service_delete',
      );

      if (!response.isSuccess) {
        debugPrint(
          '[DesignService] Delete failed: HTTP ${response.statusCode} ${response.body}',
        );
        return false;
      }

      // Drop just this design from the caches — the rest of the list is
      // still valid, so no full refetch is needed.
      _removeCachedDesign(designId);
      _favoriteChanges.add(null);
      return true;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      debugPrint('[DesignService] Error deleting design $designId: $e');
      return false;
    }
  }

  /// Toggles a design's favorite flag.
  static Future<bool> setFavorite(String designId, bool isFavorite) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId/favorite'));

      final response = await AuthenticatedApiClient.requestJson(
        method: 'PATCH',
        uri: uri,
        user: user,
        body: jsonEncode({'isFavorite': isFavorite}),
        moderationSource: 'design_service_set_favorite',
      );

      if (!response.isSuccess) {
        debugPrint(
          '[DesignService] Favorite failed: HTTP ${response.statusCode} ${response.body}',
        );
        return false;
      }

      // The outcome is fully known client-side — patch the caches in place
      // instead of invalidating the whole design list.
      _patchCachedDesign(
        designId,
        (design) => design.copyWith(isFavorite: isFavorite),
      );
      _favoriteChanges.add(null);
      return true;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      debugPrint('[DesignService] Error setting favorite for $designId: $e');
      return false;
    }
  }

  /// Favorite list fetched from the backend, refreshed after local favorite
  /// mutations so the tab stays in sync with API state.
  static Stream<List<Design>> watchFavoriteDesigns({int limit = 100}) async* {
    yield await fetchFavoriteDesigns(limit: limit);
    await for (final _ in _favoriteChanges.stream) {
      yield await fetchFavoriteDesigns(limit: limit);
    }
  }

  /// Rename a design by saving a custom display name.
  static Future<bool> renameDesign(String designId, String name) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(ApiConfig.endpoint('/designs/$designId'));

      final response = await AuthenticatedApiClient.requestJson(
        method: 'PATCH',
        uri: uri,
        user: user,
        body: jsonEncode({'customName': name}),
        moderationSource: 'design_service_rename',
      );

      if (!response.isSuccess) {
        debugPrint(
          '[DesignService] Rename failed: HTTP ${response.statusCode} ${response.body}',
        );
        return false;
      }

      // Patch the new name into the caches in place instead of dropping
      // them — no refetch, and no stale-name flash on the next open.
      final trimmedName = name.trim();
      _patchCachedDesign(
        designId,
        (design) => design.copyWith(
          customName: trimmedName,
          clearCustomName: trimmedName.isEmpty,
        ),
      );
      _favoriteChanges.add(null);
      return true;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      debugPrint('[DesignService] Error renaming design $designId: $e');
      return false;
    }
  }

  /// Creates or returns a stable share link for a design.
  static Future<Map<String, String>?> createShareLink(String designId) async {
    try {
      final user = _requireSignedInUser();
      final uri = Uri.parse(
        ApiConfig.endpoint('/designs/$designId/share-link'),
      );

      final response = await AuthenticatedApiClient.requestJson(
        method: 'POST',
        uri: uri,
        user: user,
        moderationSource: 'design_service_share_link',
      );

      if (!response.isSuccess) {
        debugPrint(
          '[DesignService] Share link failed: HTTP ${response.statusCode} ${response.body}',
        );
        return null;
      }

      final payload = response.json;
      if (payload == null) return null;
      final shareUrlRaw = payload['shareUrl'];
      final appUrlRaw = payload['appUrl'];
      if (shareUrlRaw is! String || shareUrlRaw.trim().isEmpty) return null;

      final result = <String, String>{'shareUrl': shareUrlRaw.trim()};
      if (appUrlRaw is String && appUrlRaw.trim().isNotEmpty) {
        result['appUrl'] = appUrlRaw.trim();
      }
      return result;
    } catch (e) {
      if (_isModerationBlockedError(e)) {
        rethrow;
      }
      if (_isTransientNetworkError(e)) {
        _logNetworkOnce(
          '[DesignService] Network unavailable while creating share link.',
        );
        return null;
      }
      debugPrint('[DesignService] Error creating share link for $designId: $e');
      return null;
    }
  }

  /// Whether the app is currently backgrounded/hidden — used to pause
  /// polling loops so they don't burn network while nothing is visible.
  /// `null` (before the first lifecycle event) counts as foreground.
  static bool get _isAppInForeground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  /// Poll the lightweight backend design summary list.
  ///
  /// Polling pauses while the app is backgrounded and resumes when it
  /// returns to the foreground.
  static Stream<List<Design>> watchUserDesigns({
    int limit = 10,
    bool skipInitialFetch = false,
  }) async* {
    if (skipInitialFetch) {
      await Future<void>.delayed(const Duration(seconds: 30));
    }
    while (FirebaseAuth.instance.currentUser != null) {
      // Skip network polls while backgrounded; recheck cheaply until the
      // app is visible again.
      if (!_isAppInForeground) {
        await Future<void>.delayed(const Duration(seconds: 5));
        continue;
      }

      try {
        final result = await fetchUserDesignsDetailed(
          limit: limit,
          forceRefresh: false,
          allowFirestoreFallback: false,
        );
        // A failed poll with nothing to show must not masquerade as an
        // empty account — keep whatever the UI already has and retry next
        // tick.
        if (result.error == null || result.designs.isNotEmpty) {
          yield result.designs;
        }
      } catch (error) {
        // Only moderation blocks propagate this far; they are reported
        // globally via ModerationGuardService. Keep the stream alive with
        // the cached list (some subscribers attach no error handler).
        final cached = cachedDesigns;
        if (cached != null) {
          yield cached.take(limit).toList();
        } else {
          rethrow;
        }
      }

      await Future<void>.delayed(const Duration(seconds: 30));
    }
  }
}

class _RecentStatusLookup {
  final DesignStatusLookup lookup;
  final DateTime fetchedAt;

  const _RecentStatusLookup({required this.lookup, required this.fetchedAt});
}

class _DesignFetchTaskResult {
  final List<Design> designs;
  final bool fromCache;
  final DesignFetchError? error;

  const _DesignFetchTaskResult({
    required this.designs,
    required this.fromCache,
    this.error,
  });
}
