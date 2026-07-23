import 'dart:async';

import '../core/constants/design_constants.dart';
import '../data/models/design.dart';
import '../data/models/furniture_item.dart';
import 'design_service.dart';
import 'room_service.dart';

/// Shared state machine for room generation workflow.
enum RoomGenerationStage {
  idle,
  generating2D,
  generated2D,
  failed2D,
  generating3DBackground,
  done3D,
  failed3DNonBlocking,
}

class RoomGenerationRequest {
  final String designId;
  final String roomImageBase64;
  final String? roomType;
  final String? style;
  final Object? budget;
  final ScaleOfChange scaleOfChange;
  final String? searchQuery;
  final int? productLimit;
  final String aspectRatio;
  final String resolution;

  const RoomGenerationRequest({
    required this.designId,
    required this.roomImageBase64,
    this.roomType,
    this.style,
    this.budget,
    this.scaleOfChange = ScaleOfChange.refresh,
    this.searchQuery,
    this.productLimit,
    this.aspectRatio = '16:9',
    this.resolution = '2K',
  });
}

class RoomGenerationSession {
  final Map<String, dynamic> raw2D;
  final String? designId;
  final String? jobId;
  final String? thumbnailUrl;
  final String? modelUrl;
  final String? threeDStatus;
  final bool hasImmediate3D;
  final List<FurnitureItem> furniture;
  final List<GeneratedRoomConcept> generatedConcepts;

  /// In-flight or resolved 3D generation result.
  final Future<String?> background3D;

  const RoomGenerationSession({
    required this.raw2D,
    required this.designId,
    required this.jobId,
    required this.thumbnailUrl,
    required this.modelUrl,
    required this.threeDStatus,
    required this.hasImmediate3D,
    required this.furniture,
    required this.generatedConcepts,
    required this.background3D,
  });
}

class RoomGenerationAcceptance {
  final String designId;
  final String? jobId;
  final String? generationStatus;
  final String? requestDisposition;

  const RoomGenerationAcceptance({
    required this.designId,
    required this.jobId,
    required this.generationStatus,
    required this.requestDisposition,
  });
}

class RoomGenerationOrchestrator {
  RoomGenerationOrchestrator._();

  static const Duration _queuePollInterval = Duration(seconds: 5);
  static const Duration _offlineQueuePollInterval = Duration(seconds: 10);
  static const Duration _queueWaitTimeout = Duration(minutes: 5);

  static Future<RoomGenerationSession> startChainedGeneration(
    RoomGenerationRequest request, {
    void Function(String message)? onProgress,
    void Function(RoomGenerationStage stage)? onStageChanged,
    void Function(RoomGenerationAcceptance acceptance)? onSubmissionAccepted,
  }) async {
    _log(
      'submission_started '
      'designId=${request.designId} '
      'roomType=${request.roomType ?? 'null'} '
      'style=${request.style ?? 'null'} '
      'scale=${request.scaleOfChange.name}',
    );
    onStageChanged?.call(RoomGenerationStage.generating2D);
    onProgress?.call('Submitting room photo...');

    final payload = GenerateRoom2DPayload(
      image: request.roomImageBase64.trim(),
      designId: request.designId,
      roomType: request.roomType?.trim().toLowerCase(),
      design: request.style?.trim().toLowerCase(),
      budget: request.budget,
      searchQuery: request.searchQuery,
      productLimit: request.productLimit,
      fully: request.scaleOfChange.usesFullyMode,
      aspectRatio: request.aspectRatio,
      resolution: request.resolution,
    );

    Room2DGenerationResult room2D;
    try {
      room2D = await RoomService.generateRoom2D(
        payload,
        onProgress: onProgress,
      );
    } catch (_) {
      onStageChanged?.call(RoomGenerationStage.failed2D);
      rethrow;
    }

    final acceptedDesignId = room2D.designId?.trim();
    if (acceptedDesignId != null && acceptedDesignId.isNotEmpty) {
      _log(
        'submission_accepted '
        'designId=$acceptedDesignId '
        'jobId=${room2D.jobId ?? 'null'} '
        'generationStatus=${room2D.generationStatus ?? 'null'} '
        'requestDisposition=${room2D.requestDisposition ?? 'null'}',
      );
      onSubmissionAccepted?.call(
        RoomGenerationAcceptance(
          designId: acceptedDesignId,
          jobId: room2D.jobId,
          generationStatus: room2D.generationStatus,
          requestDisposition: room2D.requestDisposition,
        ),
      );
    }

    final raw = room2D.raw;
    final furnitureFromResponse = RoomService.parseFurniture(raw);
    final fallbackFurniture = MockFurnitureData.forDesign(
      request.roomType ?? 'Living Room',
      request.style ?? 'Modern',
    );
    final furniture = furnitureFromResponse.isNotEmpty
        ? furnitureFromResponse
        : fallbackFurniture;
    final thumbnailUrl =
        RoomService.extractGeneratedImage(raw) ??
        RoomService.extractThumbnailUrl(raw);
    final generatedConcepts = room2D.concepts;
    final hasRenderablePreview =
        (thumbnailUrl ?? '').trim().isNotEmpty ||
        generatedConcepts.any((concept) => concept.hasImage);
    if (!hasRenderablePreview) {
      final designId = room2D.designId;
      if (designId == null || designId.isEmpty) {
        throw const ApiException(
          'Design generation finished but returned no preview image.',
        );
      }

      return _waitForQueuedDesign(
        request: request,
        designId: designId,
        initialGenerationStatus: room2D.generationStatus,
        onProgress: onProgress,
        onStageChanged: onStageChanged,
      );
    }

    onStageChanged?.call(RoomGenerationStage.generated2D);

    final immediateModelUrl = RoomService.extractStorageUrl(raw);
    final hasImmediate3D =
        immediateModelUrl != null && immediateModelUrl.isNotEmpty;

    final Future<String?> background3DFuture;
    if (hasImmediate3D) {
      background3DFuture = Future<String?>.value(immediateModelUrl);
      onStageChanged?.call(RoomGenerationStage.done3D);
    } else {
      // The result screen decides when to call `/rooms/generate-space`.
      // Single-concept flows trigger it automatically; multi-concept flows
      // wait for the user to pick a concept first.
      background3DFuture = Future<String?>.value(null);
    }

    return RoomGenerationSession(
      raw2D: raw,
      designId: room2D.designId,
      jobId: room2D.jobId,
      thumbnailUrl: thumbnailUrl,
      modelUrl: immediateModelUrl,
      threeDStatus: room2D.threeDStatus,
      hasImmediate3D: hasImmediate3D,
      furniture: furniture,
      generatedConcepts: generatedConcepts,
      background3D: background3DFuture,
    );
  }

  static Future<RoomGenerationSession> _waitForQueuedDesign({
    required RoomGenerationRequest request,
    required String designId,
    required String? initialGenerationStatus,
    void Function(String message)? onProgress,
    void Function(RoomGenerationStage stage)? onStageChanged,
  }) async {
    final initialStatus = initialGenerationStatus?.trim().toLowerCase();
    _log(
      'polling_started designId=$designId initialGenerationStatus=${initialStatus ?? 'null'}',
    );
    if (initialStatus == 'queued') {
      onProgress?.call(
        'Design generation is queued and will continue in the background...',
      );
    } else {
      onProgress?.call('Generating room design...');
    }

    final deadline = DateTime.now().add(_queueWaitTimeout);
    while (DateTime.now().isBefore(deadline)) {
      final lookup = await DesignService.getDesignStatusLookup(designId);
      if (lookup.notFound) {
        _log(
          'post_acceptance_404_error designId=$designId '
          'stage=queued_wait error=${lookup.errorMessage ?? 'design_not_found'}',
        );
        throw const ApiException(
          'Your request was accepted, but its design status could not be found.',
          statusCode: 404,
        );
      }
      final snapshot = lookup.snapshot;

      if (snapshot != null) {
        if (snapshot.isCompleted && snapshot.hasPreview) {
          final design = await DesignService.getAuthoritativeDesign(designId);
          if (design != null) {
            onStageChanged?.call(RoomGenerationStage.generated2D);
            return _sessionFromRecoveredDesign(design, request);
          }
        }

        if (snapshot.isFailed) {
          throw ApiException(
            snapshot.generationError ??
                'Design generation failed. Please try again.',
            statusCode: 422,
          );
        }

        if (snapshot.isQueued) {
          onProgress?.call(
            'Design generation is queued and will continue in the background...',
          );
        } else if (snapshot.isProcessing || snapshot.generationRecordExists) {
          onProgress?.call('Generating room design...');
        }
      } else if (lookup.isAuthoritativeUnavailable) {
        onProgress?.call('Checking saved design status...');
      }

      await Future<void>.delayed(
        lookup.networkUnavailable
            ? _offlineQueuePollInterval
            : _queuePollInterval,
      );
    }

    throw const ApiException(
      'Design generation continues in the background. Check your Designs tab again shortly.',
      statusCode: 408,
    );
  }

  static RoomGenerationSession _sessionFromRecoveredDesign(
    Design design,
    RoomGenerationRequest request,
  ) {
    final furniture = _furnitureFromDesign(design);
    final fallbackFurniture = MockFurnitureData.forDesign(
      request.roomType ?? 'Living Room',
      request.style ?? 'Modern',
    );
    final resolvedFurniture = furniture.isNotEmpty
        ? furniture
        : fallbackFurniture;
    final generatedConcepts = _conceptsFromDesign(design, resolvedFurniture);
    final thumbnailUrl =
        design.thumbnailUrl ??
        generatedConcepts
            .map((concept) => concept.generatedImage)
            .firstWhere(
              (image) => (image ?? '').trim().isNotEmpty,
              orElse: () => null,
            );
    final modelUrl = design.modelUrl;
    final hasImmediate3D = (modelUrl ?? '').trim().isNotEmpty;

    final raw2D = <String, dynamic>{
      'designId': design.id,
      if (design.generationStatus != null)
        'generationStatus': design.generationStatus,
      if (design.thumbnailUrl != null) 'generatedImage': design.thumbnailUrl,
      if (design.modelUrl != null) 'modelUrl': design.modelUrl,
      if (design.threeDStatus != null) 'threeDStatus': design.threeDStatus,
      if (design.generatedConceptsData.isNotEmpty)
        'generatedConcepts': design.generatedConceptsData,
    };

    final Future<String?> background3DFuture = hasImmediate3D
        ? Future<String?>.value(modelUrl)
        : Future<String?>.value(null);

    return RoomGenerationSession(
      raw2D: raw2D,
      designId: design.id,
      jobId: null,
      thumbnailUrl: thumbnailUrl,
      modelUrl: modelUrl,
      threeDStatus: design.threeDStatus,
      hasImmediate3D: hasImmediate3D,
      furniture: resolvedFurniture,
      generatedConcepts: generatedConcepts,
      background3D: background3DFuture,
    );
  }

  static List<FurnitureItem> _furnitureFromDesign(Design design) {
    return design.furniture
        .map(
          (item) => FurnitureItem(
            name: item.name,
            shortName: item.shortName,
            brand: item.brand,
            price: item.price,
            category: item.category,
            icon: MockFurnitureData.modernLivingRoom.first.icon,
            imageUrl: item.imageUrl,
            productUrl: item.url ?? item.originalUrl,
            instructions: item.instructions,
            images: item.imageUrls.isNotEmpty ? item.imageUrls : null,
          ),
        )
        .toList(growable: false);
  }

  static List<GeneratedRoomConcept> _conceptsFromDesign(
    Design design,
    List<FurnitureItem> furniture,
  ) {
    if (design.generatedConceptsData.isNotEmpty) {
      final persistedConcepts = RoomService.parseGeneratedConcepts({
        'generatedConcepts': design.generatedConceptsData,
      });
      if (persistedConcepts.isNotEmpty) {
        return persistedConcepts
            .map(
              (concept) => concept.furniture.isEmpty && furniture.isNotEmpty
                  ? GeneratedRoomConcept(
                      index: concept.index,
                      generatedImage: concept.generatedImage,
                      furniture: furniture,
                    )
                  : concept,
            )
            .toList(growable: false);
      }
    }

    final image = design.thumbnailUrl?.trim();
    if ((image ?? '').isEmpty && furniture.isEmpty) {
      return const [];
    }

    return [
      GeneratedRoomConcept(
        index: 1,
        generatedImage: image,
        furniture: furniture,
      ),
    ];
  }

  static void _log(String message) {
    // Keep lifecycle logs compact and searchable across flows.
    // ignore: avoid_print
    print('[RoomGenerationOrchestrator] $message');
  }
}
