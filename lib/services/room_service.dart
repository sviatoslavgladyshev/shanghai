import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart' show debugPrint;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:hugeicons/hugeicons.dart';
import '../core/config/api_config.dart';
import '../data/models/furniture_item.dart';
import '../core/utils/storage_url_utils.dart';
import 'api_exceptions.dart';
import 'authenticated_api_client.dart';
import 'authoritative_generation_models.dart';
import 'moderation_guard_service.dart';
import 'usage_service.dart';

// ApiException/AuthenticationException historically lived in this file;
// re-export so existing `import 'room_service.dart'` call sites keep working.
export 'api_exceptions.dart';

typedef JsonMap = Map<String, dynamic>;

class GenerateRoom2DPayload {
  final String image;
  final String? roomType;
  final String? design;
  final Object? budget;
  final String? designId;
  final String? firebaseSubcollectionPath;
  final String? searchQuery;
  final int? productLimit;
  final bool fully;
  final String aspectRatio;
  final String resolution;

  const GenerateRoom2DPayload({
    required this.image,
    this.roomType,
    this.design,
    this.budget,
    this.designId,
    this.firebaseSubcollectionPath,
    this.searchQuery,
    this.productLimit,
    this.fully = false,
    this.aspectRatio = '16:9',
    this.resolution = '2K',
  });

  JsonMap toJson() {
    return {
      'image': image,
      if (roomType != null) 'roomType': roomType,
      if (design != null) 'design': design,
      'budget': budget,
      if (designId != null) 'designId': designId,
      if (firebaseSubcollectionPath != null)
        'firebaseSubcollectionPath': firebaseSubcollectionPath,
      if (searchQuery != null) 'searchQuery': searchQuery,
      if (productLimit != null) 'productLimit': productLimit,
      'fully': fully,
      'aspectRatio': aspectRatio,
      'resolution': resolution,
    };
  }
}

class GeneratedRoomConcept {
  final int index;
  final String? generatedImage;
  final List<FurnitureItem> furniture;

  const GeneratedRoomConcept({
    required this.index,
    this.generatedImage,
    this.furniture = const [],
  });

  bool get hasImage => (generatedImage ?? '').trim().isNotEmpty;
}

class GenerateRoom3DPayload {
  final String? imageBase64;
  final String? roomImage;
  final String? sceneName;
  final String? designId;

  const GenerateRoom3DPayload({
    this.imageBase64,
    this.roomImage,
    this.sceneName,
    this.designId,
  }) : assert(
         imageBase64 != null || roomImage != null,
         'At least one of imageBase64 or roomImage is required',
       );

  JsonMap toJson() {
    return {
      if (imageBase64 != null) 'imageBase64': imageBase64,
      if (roomImage != null) 'roomImage': roomImage,
      if (sceneName != null) 'sceneName': sceneName,
      if (designId != null) 'designId': designId,
    };
  }
}

class GenerateRoom3DWLPayload {
  final String? imageUri;
  final String? textPrompt;
  final String? displayName;
  final JsonMap? worldPrompt;
  final String? designId;

  const GenerateRoom3DWLPayload({
    this.imageUri,
    this.textPrompt,
    this.displayName,
    this.worldPrompt,
    this.designId,
  }) : assert(
         (imageUri != null && imageUri != '') || worldPrompt != null,
         'Either imageUri or worldPrompt is required',
       );

  JsonMap toJson() {
    return {
      if (imageUri != null) 'image_uri': imageUri,
      if (textPrompt != null) 'text_prompt': textPrompt,
      if (displayName != null) 'display_name': displayName,
      if (worldPrompt != null) 'world_prompt': worldPrompt,
      if (designId != null) 'designId': designId,
    };
  }
}

class Room2DGenerationResult {
  final JsonMap raw;
  final String? generatedImage;
  final String? designId;
  final String? jobId;
  final String? designSaveError;
  final String? generationStatus;
  final String? requestDisposition;
  final String? threeDStatus;
  final List<GeneratedRoomConcept> concepts;

  const Room2DGenerationResult({
    required this.raw,
    this.generatedImage,
    this.designId,
    this.jobId,
    this.designSaveError,
    this.generationStatus,
    this.requestDisposition,
    this.threeDStatus,
    this.concepts = const [],
  });
}

class Room3DGenerationResult {
  final JsonMap raw;
  final String? storageUrl;
  final String? designId;
  final String? jobId;
  final bool firebaseSaved;
  final String? firebasePath;
  final String? threeDStatus;
  final bool skipped;
  final String? skipReason;
  final String? requestDisposition;

  const Room3DGenerationResult({
    required this.raw,
    this.storageUrl,
    this.designId,
    this.jobId,
    required this.firebaseSaved,
    this.firebasePath,
    this.threeDStatus,
    this.skipped = false,
    this.skipReason,
    this.requestDisposition,
  });
}

class Room3DGenerationResultWL {
  final JsonMap raw;
  final String? storageUrl;
  final String? designId;
  final bool firebaseSaved;
  final String? firebasePath;
  final JsonMap? mediaAsset;
  final JsonMap? uploadInfo;

  const Room3DGenerationResultWL({
    required this.raw,
    this.storageUrl,
    this.designId,
    required this.firebaseSaved,
    this.firebasePath,
    this.mediaAsset,
    this.uploadInfo,
  });

  String? get mediaAssetId {
    final candidates = [
      mediaAsset?['id'],
      mediaAsset?['assetId'],
      raw['mediaAssetId'],
    ];
    for (final value in candidates) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }
}

class RoomService {
  static const Duration _requestTimeout = Duration(seconds: 30);
  static const Duration _analyzeRequestTimeout = Duration(seconds: 180);
  static const Duration _threeDRequestTimeout = Duration(seconds: 180);
  static const bool _enableVerboseRawResponseLogging = bool.fromEnvironment(
    'ROOM_SERVICE_LOG_RAW',
    defaultValue: false,
  );
  static bool _didLogRawResponseHint = false;

  static void _logLargePayload(String label, String payload) {
    const chunkSize = 1200;
    debugPrint('$label (len=${payload.length})');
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

  static String _snippet(String payload, {int max = 240}) {
    final compact = payload.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.isEmpty) return '';
    if (compact.length <= max) return compact;
    return '${compact.substring(0, max)}...';
  }

  // ---------------------------------------------------------------------------
  // Public API methods
  // ---------------------------------------------------------------------------

  /// Calls POST /rooms/analyze-and-generate (2D design generation).
  static Future<Room2DGenerationResult> generateRoom2D(
    GenerateRoom2DPayload payload, {
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('Generating room design…');

    final user = _requireSignedInUser();
    final body = _buildAnalyzeAndGenerateBody(payload, userId: user.uid);
    final result = await _postJson(
      ApiConfig.endpoint('/rooms/analyze-and-generate'),
      body: body,
      user: user,
      timeout: _analyzeRequestTimeout,
    );

    final generated = extractGeneratedImage(result);
    final designId = _firstNonEmptyString([
      result['designId'],
      _asMap(result['summary'])?['designId'],
      _asMap(result['workflow'])?['designId'],
    ]);

    final designSaveError = _firstNonEmptyString([
      result['designSaveError'],
      _asMap(result['summary'])?['designSaveError'],
    ]);
    final generationError = _firstNonEmptyString([
      result['generationError'],
      result['error'],
      _asMap(result['summary'])?['generationError'],
      _asMap(result['summary'])?['error'],
    ]);
    final generationStatus = _firstNonEmptyString([
      result['generationStatus'],
      _asMap(result['summary'])?['generationStatus'],
      _asMap(result['workflow'])?['generationStatus'],
    ]);
    final jobId = _firstNonEmptyString([
      result['jobId'],
      result['generationJobId'],
    ]);
    final requestDisposition = _firstNonEmptyString([
      result['requestDisposition'],
    ]);
    final concepts = parseGeneratedConcepts(result);
    final threeDStatus = _firstNonEmptyString([
      result['threeDStatus'],
      _asMap(result['summary'])?['threeDStatus'],
      _asMap(result['workflow'])?['threeDStatus'],
    ]);

    debugPrint(
      '[RoomService] normalize 2D -> image:${generated != null} '
      'designId:${designId ?? 'null'} '
      'generationStatus:${generationStatus ?? 'null'} '
      'threeDStatus:${threeDStatus ?? 'null'}',
    );

    if (designId == null || designId.isEmpty) {
      final message =
          designSaveError ??
          'Server returned a 2D result without a designId. Please retry.';
      debugPrint('[RoomService] ERROR: $message');
      throw ApiException(message);
    }

    final hasPreviewImage =
        (generated ?? '').trim().isNotEmpty ||
        concepts.any((concept) => concept.hasImage);
    final normalizedGenerationState = parseBackendGenerationState(
      generationStatus,
    );
    final isQueuedOrAccepted = _isAcceptedPending2DStatus(generationStatus);
    if (!hasPreviewImage &&
        (normalizedGenerationState == BackendGenerationState.failed ||
            normalizedGenerationState == BackendGenerationState.cancelled)) {
      throw ApiException(
        generationError ??
            designSaveError ??
            'Design generation failed. Please retry.',
      );
    }
    if (!hasPreviewImage && !isQueuedOrAccepted) {
      const message =
          'Server saved the design but returned no preview image. Please retry.';
      debugPrint('[RoomService] ERROR: $message');
      throw const ApiException(message);
    }

    return Room2DGenerationResult(
      raw: result,
      generatedImage: generated,
      designId: designId,
      jobId: jobId,
      designSaveError: designSaveError,
      generationStatus: generationStatus,
      requestDisposition: requestDisposition,
      threeDStatus: threeDStatus,
      concepts: concepts,
    );
  }

  static Future<Room3DGenerationResultWL> generateRoom3DWL(
    GenerateRoom3DWLPayload payload, {
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('Generating 3D space with WL…');

    final user = _requireSignedInUser();
    final result = await _postJson(
      ApiConfig.endpoint('/rooms/generate-space'),
      body: payload.toJson(),
      user: user,
      timeout: _threeDRequestTimeout,
    );

    final storageUrl = extractStorageUrl(result);
    final designId = _firstNonEmptyString([
      result['designId'],
      _asMap(result['summary'])?['designId'],
    ]);
    final firebaseSaved = _toBool(result['firebaseSaved']) ?? false;
    final firebasePath = _firstNonEmptyString([
      result['firebasePath'],
      result['firebase_gs_path'],
    ]);
    final mediaAsset =
        _asMap(result['media_asset']) ?? _asMap(result['mediaAsset']);
    final uploadInfo =
        _asMap(result['upload_info']) ?? _asMap(result['uploadInfo']);

    debugPrint(
      '[RoomService] normalize 3D WL -> storage:${storageUrl != null} designId:${designId ?? 'null'} firebaseSaved:$firebaseSaved mediaAsset:${mediaAsset != null}',
    );

    return Room3DGenerationResultWL(
      raw: result,
      storageUrl: storageUrl,
      designId: designId,
      firebaseSaved: firebaseSaved,
      firebasePath: firebasePath,
      mediaAsset: mediaAsset,
      uploadInfo: uploadInfo,
    );
  }

  static Future<Room3DGenerationResult> generateRoom3D(
    GenerateRoom3DPayload payload, {
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('Generating 3D space…');

    final user = _requireSignedInUser();
    final result = await _postJson(
      ApiConfig.endpoint('/rooms/generate-space'),
      body: payload.toJson(),
      user: user,
      timeout: _threeDRequestTimeout,
    );

    final storageUrl = extractStorageUrl(result);
    final designId = _firstNonEmptyString([
      result['designId'],
      _asMap(result['summary'])?['designId'],
    ]);
    final firebaseSaved = _toBool(result['firebaseSaved']) ?? false;
    final firebasePath = _firstNonEmptyString([
      result['firebasePath'],
      result['firebase_gs_path'],
    ]);
    final jobId = _firstNonEmptyString([result['jobId']]);
    final threeDStatus = _firstNonEmptyString([
      result['threeDStatus'],
      _asMap(result['summary'])?['threeDStatus'],
      _asMap(result['workflow'])?['threeDStatus'],
    ]);
    final skipped = _toBool(result['skipped']) ?? false;
    final skipReason = _firstNonEmptyString([result['skipReason']]);
    final requestDisposition = _firstNonEmptyString([
      result['requestDisposition'],
    ]);

    debugPrint(
      '[RoomService] normalize 3D -> storage:${storageUrl != null} '
      'designId:${designId ?? 'null'} '
      'threeDStatus:${threeDStatus ?? 'null'} '
      'skipped:$skipped firebaseSaved:$firebaseSaved',
    );

    return Room3DGenerationResult(
      raw: result,
      storageUrl: storageUrl,
      designId: designId,
      jobId: jobId,
      firebaseSaved: firebaseSaved,
      firebasePath: firebasePath,
      threeDStatus: threeDStatus,
      skipped: skipped,
      skipReason: skipReason,
      requestDisposition: requestDisposition,
    );
  }

  /// Backward-compatible alias for previous naming.
  static Future<Room3DGenerationResult> generateRoom3DInBackground(
    GenerateRoom3DPayload payload, {
    void Function(String message)? onProgress,
  }) {
    return generateRoom3D(payload, onProgress: onProgress);
  }

  static Future<Room3DGenerationResult> generate3DFromImageSource(
    String imageSource, {
    String? designId,
    void Function(String message)? onProgress,
  }) async {
    final normalized = imageSource.trim();
    if (normalized.isEmpty) {
      return const Room3DGenerationResult(
        raw: <String, dynamic>{},
        firebaseSaved: false,
        skipped: true,
        skipReason: 'missing_image_source',
      );
    }
    final payload = ApiConfig.isHttpUrl(normalized)
        ? GenerateRoom3DPayload(roomImage: normalized, designId: designId)
        : GenerateRoom3DPayload(imageBase64: normalized, designId: designId);
    return generateRoom3D(payload, onProgress: onProgress);
  }

  static bool isRetriable3DError(Object error) {
    if (error is TimeoutException) return true;
    if (isTransientNetworkError(error)) return true;
    if (error is ApiException) {
      final status = error.statusCode;
      if (status == null) return true;
      if (status >= 500) return true;
      if (status == 408 || status == 429) return true;
      return false;
    }
    return false;
  }

  static bool _isAcceptedPending2DStatus(String? value) {
    final normalized = value?.trim().toLowerCase();
    return normalized == 'queued' ||
        normalized == 'processing' ||
        normalized == 'pending' ||
        normalized == 'running' ||
        normalized == 'in_progress' ||
        normalized == 'completed';
  }

  static bool isTransientNetworkError(Object error) {
    if (error is SocketException) return true;
    if (error is TimeoutException) return true;
    if (error is http.ClientException) return true;
    if (error is FirebaseAuthException &&
        error.code.trim().toLowerCase() == 'network-request-failed') {
      return true;
    }
    final message = error.toString().toLowerCase();
    if (message.contains('failed host lookup')) return true;
    if (message.contains('unable to resolve host')) return true;
    if (message.contains('no address associated with hostname')) return true;
    if (message.contains('socketexception')) return true;
    if (message.contains('connection abort')) return true;
    if (message.contains('broken pipe')) return true;
    if (message.contains('network-request-failed')) return true;
    if (message.contains('timed out')) return true;
    return false;
  }

  static String userFacingErrorMessage(
    Object error, {
    bool afterRecoveryAttempt = false,
  }) {
    if (isTransientNetworkError(error)) {
      return afterRecoveryAttempt
          ? 'Network is unavailable. We could not confirm your design status. Reconnect and try again.'
          : 'No internet connection right now. Please reconnect and try again.';
    }

    if (error is AuthenticationException) {
      return 'Please sign in again and retry.';
    }

    if (isRetriable3DError(error)) {
      return afterRecoveryAttempt
          ? 'We lost connection before your design could open. It may still finish in the background. Check your Designs tab again in a moment.'
          : 'Connection to the server was interrupted. We are still checking for your saved design.';
    }

    if (error is ApiException) {
      final lowerMessage = error.message.trim().toLowerCase();
      if (lowerMessage.contains('app check')) {
        return 'We could not verify this app session. Please retry.';
      }

      switch (error.statusCode) {
        case 401:
          return lowerMessage.contains('token')
              ? 'Your session expired. Please sign in again and retry.'
              : 'We could not verify your session. Please retry.';
        case 402:
          if (error.code == 'MONTHLY_QUOTA_EXHAUSTED') {
            return 'You have used all ${UsageService.liveProGenerationLimit} Pro generations for this month.';
          }
          return 'You have used all ${UsageService.liveFreeDesignLimit} free refine designs. Subscribe to continue.';
        case 403:
          if (error.code == 'PRO_REQUIRED') {
            return 'Reimagine is included with Ateno Pro.';
          }
          return 'This request is not allowed right now. Please try again shortly.';
        case 404:
          return 'We could not find that generation result. Please try again.';
        case 408:
          return afterRecoveryAttempt
              ? 'This request took too long to reopen automatically. Check your Designs tab again in a moment.'
              : 'This is taking longer than expected. We are still checking for your saved design.';
        case 429:
          return 'Too many requests right now. Please wait a moment and retry.';
      }

      final cleaned = error.message.trim();
      final lower = cleaned.toLowerCase();
      final looksTechnical =
          cleaned.contains('http://') ||
          cleaned.contains('https://') ||
          cleaned.contains('package:') ||
          cleaned.contains('socket') ||
          cleaned.contains('clientexception') ||
          cleaned.contains('stack trace') ||
          lower.contains('uri=') ||
          lower.contains('exception:');
      if (!looksTechnical && cleaned.isNotEmpty && cleaned.length <= 140) {
        return cleaned;
      }
    }

    return 'Something went wrong while generating your design. Please try again.';
  }

  // ---------------------------------------------------------------------------
  // Auth helper
  // ---------------------------------------------------------------------------

  static User _requireSignedInUser() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const AuthenticationException('Not signed in');
    }
    return user;
  }

  static JsonMap _buildAnalyzeAndGenerateBody(
    GenerateRoom2DPayload payload, {
    String? userId,
  }) {
    final body = payload.toJson();
    final resolvedPath =
        payload.firebaseSubcollectionPath ?? _designSubcollectionPath(userId);
    if (resolvedPath != null && resolvedPath.isNotEmpty) {
      body['firebaseSubcollectionPath'] = resolvedPath;
    }
    return body;
  }

  static String? _designSubcollectionPath(String? userId) {
    final normalizedUserId = userId?.trim();
    if (normalizedUserId == null || normalizedUserId.isEmpty) {
      return null;
    }
    return 'users/$normalizedUserId/designs';
  }

  // ---------------------------------------------------------------------------
  // Shared HTTP helper
  // ---------------------------------------------------------------------------

  static Future<JsonMap> _postJson(
    String url, {
    required JsonMap body,
    User? user,
    Duration? timeout,
  }) async {
    debugPrint('[RoomService] POST $url');
    debugPrint('[RoomService] Body keys: ${body.keys.toList()}');
    for (final key in body.keys) {
      final val = body[key];
      if (val is String && val.length > 200) {
        debugPrint('[RoomService]   $key: String(${val.length} chars)');
      } else {
        debugPrint('[RoomService]   $key: $val');
      }
    }

    final resolvedUser = user ?? FirebaseAuth.instance.currentUser;
    final response =
        await (resolvedUser == null
                ? http.post(
                    Uri.parse(url),
                    headers: <String, String>{
                      'Content-Type': 'application/json',
                    },
                    body: jsonEncode(body),
                  )
                : AuthenticatedApiClient.post(
                    Uri.parse(url),
                    user: resolvedUser,
                    body: jsonEncode(body),
                    // Generation endpoints legitimately run for minutes;
                    // without this the client's default timeout would cut
                    // them off early.
                    timeout: timeout ?? _requestTimeout,
                  ))
            .timeout(
              timeout ?? _requestTimeout,
              onTimeout: () {
                throw const ApiException('Request timed out', statusCode: 408);
              },
            );

    debugPrint('[RoomService] Response status: ${response.statusCode}');
    final bodyStr = response.body;
    final contentType = response.headers['content-type'] ?? 'unknown';
    debugPrint('[RoomService] Response content-type: $contentType');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final snippet = bodyStr.length > 400
          ? '${bodyStr.substring(0, 400)}...'
          : bodyStr;
      debugPrint('[RoomService] Error body snippet: $snippet');
    } else {
      debugPrint('[RoomService] Response body length: ${bodyStr.length}');
    }

    final shouldLogRawResponse =
        url.contains('/rooms/analyze-and-generate') ||
        url.contains('/rooms/generate-space');
    if (shouldLogRawResponse && _enableVerboseRawResponseLogging) {
      _logLargePayload('[RoomService] Raw response for $url', bodyStr);
    } else if (shouldLogRawResponse) {
      if (!_didLogRawResponseHint) {
        debugPrint(
          '[RoomService] Raw response chunk logging is disabled. '
          'Use --dart-define=ROOM_SERVICE_LOG_RAW=true to enable.',
        );
        _didLogRawResponseHint = true;
      }
      final brief = _snippet(bodyStr);
      if (brief.isNotEmpty) {
        debugPrint('[RoomService] Response snippet: $brief');
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final blocked = await ModerationGuardService.handleHttpError(
        statusCode: response.statusCode,
        responseBody: bodyStr,
        source: 'room_service',
      );
      if (blocked) {
        throw const AccountBannedException('This account is banned.');
      }

      JsonMap errorBody = {};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          errorBody = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        errorBody = {'error': 'HTTP ${response.statusCode}'};
      }
      final message = extractErrorMessage(errorBody);
      final code = _firstNonEmptyString([
        errorBody['error'],
        errorBody['code'],
      ]);
      debugPrint('[RoomService] ERROR: $message');
      throw ApiException(message, statusCode: response.statusCode, code: code);
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      final brief = _snippet(bodyStr);
      final message =
          'Unexpected response format from server (expected JSON object).';
      debugPrint('[RoomService] ERROR: $message');
      if (brief.isNotEmpty) {
        debugPrint('[RoomService] Non-JSON body snippet: $brief');
      }
      throw ApiException(message, statusCode: response.statusCode);
    }

    if (decoded is! Map) {
      final message =
          'Unexpected response format from server (expected JSON object).';
      debugPrint('[RoomService] ERROR: $message type=${decoded.runtimeType}');
      throw ApiException(message, statusCode: response.statusCode);
    }

    final data = Map<String, dynamic>.from(decoded);
    final status = data['status']?.toString();
    final success = data['success'];
    if (status == 'error') {
      final message = extractErrorMessage(data);
      debugPrint('[RoomService] API status=error: $message');
      throw ApiException(message, statusCode: response.statusCode);
    }
    if (success == false) {
      final message = extractErrorMessage(data);
      debugPrint('[RoomService] API success=false: $message');
      throw ApiException(message, statusCode: response.statusCode);
    }
    data.remove('status');
    debugPrint('[RoomService] Parsed response keys: ${data.keys.toList()}');
    return data;
  }

  // ---------------------------------------------------------------------------
  // Response parsing helpers
  // ---------------------------------------------------------------------------

  static bool isJsonMap(dynamic value) => value is Map;

  static JsonMap? _asMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static String? _firstNonEmptyString(List<dynamic> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static bool? _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true') return true;
      if (normalized == 'false') return false;
    }
    return null;
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static dynamic _firstNonNull(List<dynamic> values) {
    for (final value in values) {
      if (value != null) return value;
    }
    return null;
  }

  static String _normalizePrice(dynamic rawPrice) {
    if (rawPrice == null) return '';
    if (rawPrice is num) return '\$${rawPrice.toString()}';

    final asString = rawPrice.toString().trim();
    if (asString.isEmpty) return '';
    if (asString.startsWith('\$')) return asString;

    final numeric = asString.replaceAll(RegExp(r'[^\d.]'), '');
    if (numeric.isNotEmpty) return '\$$numeric';
    return asString;
  }

  static List<String> _extractImageUrls(dynamic source) {
    final urls = <String>[];

    void add(dynamic value) {
      if (value is! String) return;
      final normalized = StorageUrlUtils.normalize(value);
      if (normalized == null || normalized.isEmpty) return;
      if (StorageUrlUtils.isLikelyImageSource(normalized)) {
        urls.add(normalized);
      }
    }

    if (source is String) {
      add(source);
      return urls;
    }

    if (source is List) {
      for (final item in source) {
        if (item is String) {
          add(item);
        } else if (item is Map) {
          add(item['url']);
          add(item['src']);
          add(item['image']);
          add(item['imageUrl']);
        }
      }
      return urls;
    }

    if (source is Map) {
      add(source['url']);
      add(source['src']);
      add(source['image']);
      add(source['imageUrl']);
    }

    return urls;
  }

  static List<FurnitureItem> _parseDirectFurnitureList(
    dynamic source, {
    String? defaultInstructions,
  }) {
    if (source is! List) return const [];

    final items = <FurnitureItem>[];
    for (final entry in source) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      final images = _extractImageUrls(
        map['imageUrls'] ??
            map['images'] ??
            map['pictures'] ??
            map['image'] ??
            map['imageUrl'] ??
            map['thumbnail'],
      );
      final imageUrl = images.isNotEmpty ? images.first : null;
      final productUrl = _firstNonEmptyString([
        map['productUrl'],
        map['product_url'],
        map['url'],
        map['originalUrl'],
        map['original_url'],
        map['link'],
      ]);
      final price = _normalizePrice(
        _firstNonNull([
          map['price'],
          map['formattedPrice'],
          map['salePrice'],
          map['originalPrice'],
          map['productPrice'],
          map['amount'],
          map['cost'],
        ]),
      );

      items.add(
        FurnitureItem(
          name:
              _firstNonEmptyString([
                map['name'],
                map['title'],
                map['productName'],
                map['shortName'],
                map['short_name'],
                map['asin'],
              ]) ??
              'Furniture item',
          shortName: _firstNonEmptyString([
            map['shortName'],
            map['short_name'],
          ]),
          brand:
              _firstNonEmptyString([
                map['brand'],
                map['retailer'],
                map['merchant'],
                map['store'],
              ]) ??
              '',
          price: price,
          category:
              _firstNonEmptyString([map['category'], map['furnitureType']]) ??
              'Furniture',
          icon: HugeIcons.strokeRoundedSofa01,
          imageUrl: imageUrl,
          productUrl: productUrl,
          instructions: _firstNonEmptyString([
            map['instructions'],
            defaultInstructions,
          ]),
          images: images.isNotEmpty ? images : null,
        ),
      );
    }

    return items;
  }

  static String? _extractFirstGeneratedImageUrl(JsonMap response) {
    final candidates = <dynamic>[
      response['images'],
      _asMap(_asMap(response['workflow'])?['generate'])?['images'],
    ];

    for (final candidate in candidates) {
      if (candidate is! Map) continue;
      final generated = candidate['generated'];
      if (generated is List && generated.isNotEmpty) {
        final first = generated.first;
        if (first is Map && first['url'] is String) {
          final normalized = StorageUrlUtils.normalize(first['url'] as String);
          if (normalized != null && normalized.isNotEmpty) return normalized;
        }
        if (first is String) {
          final normalized = StorageUrlUtils.normalize(first);
          if (normalized != null && normalized.isNotEmpty) return normalized;
        }
      }
    }

    return null;
  }

  static List<FurnitureItem> _parseConceptFurniture(dynamic source) {
    return _parseDirectFurnitureList(source);
  }

  static List<GeneratedRoomConcept> parseGeneratedConcepts(JsonMap response) {
    final output = response['output'] ?? response['generatedConcepts'];
    final concepts = <GeneratedRoomConcept>[];

    void addConcept(Map<String, dynamic> item, int fallbackIndex) {
      final generatedImage = StorageUrlUtils.normalize(
        _firstNonEmptyString([
          item['thumbnailUrl'],
          item['generatedImage'],
          item['roomImage_resultUrl'],
          item['generatedImageUrl'],
          item['image'],
          item['roomImage_result'],
          item['result'],
        ]),
      );
      final parsedFurniture = parseFurniture(item);
      final fallbackFurniture = _parseConceptFurniture(
        item['thumbnails'] ?? item['furniture'] ?? item['products'],
      );

      concepts.add(
        GeneratedRoomConcept(
          index: _toInt(item['designIndex']) ?? fallbackIndex,
          generatedImage: generatedImage,
          furniture: parsedFurniture.isNotEmpty
              ? parsedFurniture
              : fallbackFurniture,
        ),
      );
    }

    if (output is List) {
      for (var i = 0; i < output.length; i++) {
        final item = output[i];
        if (item is Map<String, dynamic>) {
          addConcept(item, i + 1);
        } else if (item is Map) {
          addConcept(Map<String, dynamic>.from(item), i + 1);
        }
      }
    } else if (output is Map<String, dynamic>) {
      addConcept(output, 1);
    } else if (output is Map) {
      addConcept(Map<String, dynamic>.from(output), 1);
    }

    if (concepts.isNotEmpty) {
      return concepts;
    }

    final fallbackImage = StorageUrlUtils.normalize(
      _firstNonEmptyString([
        response['generatedImage'],
        response['image'],
        response['roomImage_result'],
        response['result'],
      ]),
    );
    final fallbackFurniture = _parseConceptFurniture(response['thumbnails']);
    if ((fallbackImage ?? '').isEmpty && fallbackFurniture.isEmpty) {
      return const [];
    }

    return [
      GeneratedRoomConcept(
        index: 1,
        generatedImage: fallbackImage,
        furniture: fallbackFurniture,
      ),
    ];
  }

  static bool _looksLikeModelSource(String? value) {
    final normalized = StorageUrlUtils.normalize(value);
    if (normalized == null || normalized.isEmpty) return false;
    if (StorageUrlUtils.isLikelyImageSource(normalized)) return false;

    final lower = normalized.toLowerCase();
    return lower.contains('.spz') ||
        lower.contains('.ply') ||
        lower.contains('.glb') ||
        lower.contains('.gltf') ||
        lower.contains('/spz') ||
        lower.contains('/glb') ||
        lower.contains('/gltf') ||
        lower.contains('/models/') ||
        lower.contains('scene') ||
        lower.contains('model');
  }

  /// Defensive error parser across backend variants.
  static String extractErrorMessage(dynamic response) {
    final map = _asMap(response);
    if (map == null) return 'Unknown error';
    final details = _asMap(map['details']);
    final stage = _firstNonEmptyString([map['stage'], details?['stage']]);
    final message =
        _firstNonEmptyString([
          map['message'],
          map['error'],
          details?['error'],
          details?['message'],
        ]) ??
        'Unknown error';
    if (stage == null || stage.isEmpty) {
      return message;
    }
    return '$message ($stage)';
  }

  /// Parses furniture items from the backend analyze-and-generate response.
  ///
  /// Prefers real products from `workflow.search[].hits[]`.
  /// Falls back to `workflow.analyze.suggestions` for basic info.
  static List<FurnitureItem> parseFurniture(Map<String, dynamic> result) {
    final items = <FurnitureItem>[];
    try {
      final directFurniture = _parseDirectFurnitureList(
        result['furniture'] ?? result['products'] ?? result['items'],
      );
      if (directFurniture.isNotEmpty) {
        return directFurniture;
      }

      final workflow = result['workflow'] as Map<String, dynamic>?;

      // Primary: real products from workflow.search[].hits[]
      final searchList = workflow?['search'];
      if (searchList is List) {
        for (final searchResult in searchList) {
          if (searchResult is Map<String, dynamic>) {
            final instructions = searchResult['instructions']?.toString();
            final hits = searchResult['hits'];
            if (hits is List) {
              for (final product in hits) {
                if (product is! Map<String, dynamic>) continue;
                final shortName = product['shortName']?.toString();
                final name =
                    (product['name'] ??
                            product['title'] ??
                            product['productName'] ??
                            product['shortName'] ??
                            'Unknown')
                        .toString();
                final price = _normalizePrice(product['price']);
                final productUrl = _firstNonEmptyString([
                  product['productUrl'],
                  product['product_url'],
                  product['url'],
                  product['link'],
                ]);

                final images = _extractImageUrls(
                  product['pictures'] ?? product['images'] ?? product['image'],
                );
                final imageUrl = images.isNotEmpty ? images.first : null;

                items.add(
                  FurnitureItem(
                    name: name,
                    shortName: shortName,
                    brand: product['brand']?.toString() ?? '',
                    price: price,
                    category: product['category']?.toString() ?? 'Furniture',
                    icon: HugeIcons.strokeRoundedSofa01,
                    imageUrl: imageUrl,
                    productUrl: productUrl,
                    instructions:
                        product['instructions']?.toString() ?? instructions,
                    images: images,
                  ),
                );
                break; // one product per search query
              }
            }
          }
        }
      }

      // Fallback: analyze suggestions (names only, no real products)
      if (items.isEmpty) {
        final analyze = workflow?['analyze'] as Map<String, dynamic>?;
        final suggestions = analyze?['suggestions'];
        if (suggestions is List) {
          for (final suggestion in suggestions) {
            if (suggestion is Map) {
              final shortName = suggestion['shortName']?.toString();
              final name =
                  (suggestion['name'] ??
                          suggestion['query'] ??
                          suggestion['item'] ??
                          suggestion['shortName'] ??
                          'Unknown')
                      .toString();
              final price = _normalizePrice(suggestion['price']);
              final productUrl = _firstNonEmptyString([
                suggestion['productUrl'],
                suggestion['product_url'],
                suggestion['url'],
                suggestion['link'],
              ]);
              final images = _extractImageUrls(
                suggestion['pictures'] ??
                    suggestion['images'] ??
                    suggestion['image'],
              );

              items.add(
                FurnitureItem(
                  name: name,
                  shortName: shortName,
                  brand: '',
                  price: price,
                  category: 'Furniture',
                  icon: HugeIcons.strokeRoundedSofa01,
                  imageUrl: images.isNotEmpty ? images.first : null,
                  productUrl: productUrl,
                  instructions: suggestion['instructions']?.toString(),
                  images: images,
                ),
              );
            } else if (suggestion is String) {
              final parts = suggestion.split(';').map((p) => p.trim()).toList();
              items.add(
                FurnitureItem(
                  name: parts.first,
                  brand: '',
                  price: parts.length >= 2 ? parts[1] : '',
                  category: 'Furniture',
                  icon: HugeIcons.strokeRoundedSofa01,
                ),
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[RoomService] Error parsing furniture: $e');
    }
    return items;
  }

  /// Extracts generated 2D room image using backend fallback order.
  /// Fallback order: `image` -> `roomImage_result` -> `result`.
  static String? extractGeneratedImage(JsonMap response) {
    final concepts = parseGeneratedConcepts(response);
    if (concepts.isNotEmpty) {
      final firstImage = concepts.first.generatedImage;
      if ((firstImage ?? '').isNotEmpty) {
        debugPrint('[RoomService] extractGeneratedImage -> concept hit');
        return firstImage;
      }
    }

    final workflow = _asMap(response['workflow']);
    final generate = _asMap(workflow?['generate']);

    final image = _firstNonEmptyString([
      _extractFirstGeneratedImageUrl(response),
      generate?['image'],
      generate?['roomImage_result'],
      generate?['result'],
      response['image'],
      response['roomImage_result'],
      response['result'],
      response['generatedImage'],
      response['roomImage_resultUrl'],
      _asMap(response['summary'])?['image'],
      _asMap(response['summary'])?['roomImage_result'],
      _asMap(response['summary'])?['result'],
    ]);

    debugPrint(
      '[RoomService] extractGeneratedImage -> ${image != null ? 'hit' : 'miss'}',
    );
    return image;
  }

  /// Contract-aligned alias for 2D generated image extraction.
  static String? extractGenerated2DImage(JsonMap response) {
    return extractGeneratedImage(response);
  }

  /// Extracts 3D storage URL using backend fallback key list.
  static String? extractStorageUrl(JsonMap response) {
    final fromTopLevel = StorageUrlUtils.extractFromResponse(response);
    if (_looksLikeModelSource(fromTopLevel)) {
      debugPrint('[RoomService] extractStorageUrl -> top-level hit');
      return fromTopLevel;
    }

    final summary = _asMap(response['summary']);
    final workflow = _asMap(response['workflow']);

    final fromSummary = StorageUrlUtils.extractFromResponse(summary);
    if (_looksLikeModelSource(fromSummary)) {
      debugPrint('[RoomService] extractStorageUrl -> summary hit');
      return fromSummary;
    }

    final fromWorkflow = StorageUrlUtils.extractFromResponse(workflow);
    if (_looksLikeModelSource(fromWorkflow)) {
      debugPrint('[RoomService] extractStorageUrl -> workflow hit');
      return fromWorkflow;
    }

    debugPrint('[RoomService] extractStorageUrl -> miss');
    return null;
  }

  /// Contract-aligned alias for 3D storage URL extraction.
  static String? extract3DStorageUrl(JsonMap response) {
    return extractStorageUrl(response);
  }

  /// Backward-compatible alias for legacy call-sites.
  static String? extractModelUrl(JsonMap result) {
    return extractStorageUrl(result);
  }

  /// Extracts the thumbnail image URL from the API response.
  static String? extractThumbnailUrl(JsonMap result) {
    final summary = _asMap(result['summary']);
    String? url;

    try {
      final images = result['images'];

      // 1. Generated images first (AI-designed room)
      if (images is Map) {
        final generated = images['generated'];
        if (generated is List && generated.isNotEmpty) {
          final first = generated[0];
          if (first is Map && first['url'] is String) {
            url = first['url'] as String;
          }
        }
      }

      // 2. Top-level generatedImage / roomImage_resultUrl
      if (url == null || url.isEmpty) {
        url =
            (extractGeneratedImage(result) ??
                    summary?['generatedImage'] ??
                    result['roomImage_resultUrl'] ??
                    summary?['roomImage_resultUrl'])
                as String?;
      }

      // 3. Fallback to base (original) photo
      if (url == null || url.isEmpty) {
        if (images is Map) {
          final base = images['base'];
          if (base is Map && base['url'] is String) {
            url = base['url'] as String;
          }
        }
      }

      url = StorageUrlUtils.normalize(url);
    } catch (e) {
      debugPrint('[RoomService] Failed to extract thumbnail: $e');
    }

    return url;
  }
}
