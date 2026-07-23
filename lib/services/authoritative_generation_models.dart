enum BackendGenerationState {
  unknown,
  queued,
  processing,
  completed,
  failed,
  cancelled,
}

enum BackendThreeDState {
  unknown,
  idle,
  queued,
  processing,
  ready,
  failed,
  cancelled,
}

BackendGenerationState parseBackendGenerationState(String? value) {
  final normalized = value?.trim().toLowerCase();
  switch (normalized) {
    case 'queued':
      return BackendGenerationState.queued;
    case 'processing':
    case 'pending':
    case 'running':
    case 'in_progress':
    case 'reserved':
      return BackendGenerationState.processing;
    case 'completed':
      return BackendGenerationState.completed;
    case 'failed':
    case 'error':
    case 'timeout':
      return BackendGenerationState.failed;
    case 'cancelled':
      return BackendGenerationState.cancelled;
    default:
      return BackendGenerationState.unknown;
  }
}

BackendThreeDState parseBackendThreeDState(String? value) {
  final normalized = value?.trim().toLowerCase();
  switch (normalized) {
    case 'idle':
      return BackendThreeDState.idle;
    case 'queued':
      return BackendThreeDState.queued;
    case 'processing':
    case 'pending':
    case 'running':
    case 'in_progress':
      return BackendThreeDState.processing;
    case 'ready':
    case 'completed':
      return BackendThreeDState.ready;
    case 'failed':
    case 'error':
    case 'timeout':
      return BackendThreeDState.failed;
    case 'cancelled':
      return BackendThreeDState.cancelled;
    default:
      return BackendThreeDState.unknown;
  }
}

bool isBackendGenerationActive(BackendGenerationState state) =>
    state == BackendGenerationState.queued ||
    state == BackendGenerationState.processing;

bool isBackendGenerationTerminal(BackendGenerationState state) =>
    state == BackendGenerationState.completed ||
    state == BackendGenerationState.failed ||
    state == BackendGenerationState.cancelled;

bool isBackendThreeDActive(BackendThreeDState state) =>
    state == BackendThreeDState.queued ||
    state == BackendThreeDState.processing;

bool isBackendThreeDTerminal(BackendThreeDState state) =>
    state == BackendThreeDState.ready ||
    state == BackendThreeDState.failed ||
    state == BackendThreeDState.cancelled;

class PendingDesignGenerationPointer {
  final String designId;
  final String? jobId;
  final DateTime startedAt;
  final double progress;
  final int generationStageIndex;
  final bool backendAccepted;
  final Map<String, Object?> selectedParameters;

  const PendingDesignGenerationPointer({
    required this.designId,
    required this.startedAt,
    this.jobId,
    this.progress = 0,
    this.generationStageIndex = 0,
    this.backendAccepted = false,
    this.selectedParameters = const {},
  });

  Map<String, dynamic> toJson() {
    final clampedProgress = progress.clamp(0.0, 1.0).toDouble();
    final clampedStage = generationStageIndex.clamp(0, 3);
    return {
      'designId': designId,
      if ((jobId ?? '').trim().isNotEmpty) 'jobId': jobId!.trim(),
      'startedAtMs': startedAt.millisecondsSinceEpoch,
      if (clampedProgress > 0) 'progress': clampedProgress,
      if (clampedStage > 0) 'generationStageIndex': clampedStage,
      if (backendAccepted) 'backendAccepted': true,
      'selectedParameters': selectedParameters.map(
        (key, value) => MapEntry(key, _jsonSafeValue(value)),
      ),
    };
  }

  static PendingDesignGenerationPointer? fromJson(Map<String, dynamic> json) {
    final designId = json['designId']?.toString().trim() ?? '';
    if (designId.isEmpty) return null;

    final rawStartedAt = json['startedAtMs'];
    final startedAt = switch (rawStartedAt) {
      final int value => DateTime.fromMillisecondsSinceEpoch(value),
      final num value => DateTime.fromMillisecondsSinceEpoch(value.toInt()),
      final String value when int.tryParse(value) != null =>
        DateTime.fromMillisecondsSinceEpoch(int.parse(value)),
      _ => DateTime.now(),
    };

    final rawProgress = json['progress'];
    final progress = switch (rawProgress) {
      final int value => value.toDouble(),
      final num value => value.toDouble(),
      final String value when double.tryParse(value) != null => double.parse(
        value,
      ),
      _ => 0.0,
    }.clamp(0.0, 1.0).toDouble();

    final rawStageIndex = json['generationStageIndex'];
    final generationStageIndex = switch (rawStageIndex) {
      final int value => value,
      final num value => value.toInt(),
      final String value when int.tryParse(value) != null => int.parse(value),
      _ => 0,
    }.clamp(0, 3);

    final selectedParameters = <String, Object?>{};
    final rawParameters = json['selectedParameters'];
    if (rawParameters is Map) {
      for (final entry in rawParameters.entries) {
        selectedParameters[entry.key.toString()] = entry.value;
      }
    }

    return PendingDesignGenerationPointer(
      designId: designId,
      jobId: json['jobId']?.toString(),
      startedAt: startedAt,
      progress: progress,
      generationStageIndex: generationStageIndex,
      backendAccepted: json['backendAccepted'] == true,
      selectedParameters: selectedParameters,
    );
  }
}

class PendingThreeDGenerationPointer {
  final String designId;
  final String? jobId;
  final String? requestedImageSource;
  final DateTime startedAt;

  const PendingThreeDGenerationPointer({
    required this.designId,
    required this.startedAt,
    this.jobId,
    this.requestedImageSource,
  });

  Map<String, dynamic> toJson() {
    return {
      'designId': designId,
      if ((jobId ?? '').trim().isNotEmpty) 'jobId': jobId!.trim(),
      if ((requestedImageSource ?? '').trim().isNotEmpty)
        'requestedImageSource': requestedImageSource!.trim(),
      'startedAtMs': startedAt.millisecondsSinceEpoch,
    };
  }

  static PendingThreeDGenerationPointer? fromJson(Map<String, dynamic> json) {
    final designId = json['designId']?.toString().trim() ?? '';
    if (designId.isEmpty) return null;

    final rawStartedAt = json['startedAtMs'];
    final startedAt = switch (rawStartedAt) {
      final int value => DateTime.fromMillisecondsSinceEpoch(value),
      final num value => DateTime.fromMillisecondsSinceEpoch(value.toInt()),
      final String value when int.tryParse(value) != null =>
        DateTime.fromMillisecondsSinceEpoch(int.parse(value)),
      _ => DateTime.now(),
    };

    return PendingThreeDGenerationPointer(
      designId: designId,
      jobId: json['jobId']?.toString(),
      requestedImageSource: json['requestedImageSource']?.toString(),
      startedAt: startedAt,
    );
  }
}

Object? _jsonSafeValue(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return value;
  }
  if (value is Enum) return value.name;
  if (value is Iterable) {
    return value.map(_jsonSafeValue).toList(growable: false);
  }
  return value.toString();
}
