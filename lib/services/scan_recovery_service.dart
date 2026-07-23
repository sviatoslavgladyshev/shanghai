import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/design.dart';
import 'authoritative_generation_models.dart';
import 'design_service.dart';
import 'original_room_image_cache.dart';
import 'scan_activity_service.dart';

enum ScanRecoveryStatus { idle, pending, completed, failed }

class ScanRecoveryState {
  final ScanRecoveryStatus status;
  final String designId;
  final String? jobId;
  final bool backendAccepted;
  final String title;
  final String message;
  final double progress;
  final int generationStageIndex;
  final String? errorMessage;
  final DateTime? startedAt;
  final Map<String, Object?> selectedParameters;

  const ScanRecoveryState({
    required this.status,
    required this.designId,
    this.jobId,
    required this.backendAccepted,
    required this.title,
    required this.message,
    required this.progress,
    required this.generationStageIndex,
    this.errorMessage,
    this.startedAt,
    this.selectedParameters = const {},
  });

  const ScanRecoveryState.idle()
    : this(
        status: ScanRecoveryStatus.idle,
        designId: '',
        jobId: null,
        backendAccepted: false,
        title: 'Creating your room design',
        message: '',
        progress: 0,
        generationStageIndex: 0,
      );

  bool get isPending => status == ScanRecoveryStatus.pending;
  bool get isCompleted => status == ScanRecoveryStatus.completed;
  bool get isFailed => status == ScanRecoveryStatus.failed;
  bool get hasTerminalState =>
      status == ScanRecoveryStatus.completed ||
      status == ScanRecoveryStatus.failed;
  bool get canContinueInBackground => isPending && backendAccepted;
  bool get canSurfaceActivity =>
      isPending || backendAccepted || hasTerminalState;

  ScanRecoveryState copyWith({
    ScanRecoveryStatus? status,
    String? designId,
    String? jobId,
    bool? backendAccepted,
    String? title,
    String? message,
    double? progress,
    int? generationStageIndex,
    String? errorMessage,
    bool clearErrorMessage = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
    Map<String, Object?>? selectedParameters,
  }) {
    return ScanRecoveryState(
      status: status ?? this.status,
      designId: designId ?? this.designId,
      jobId: jobId ?? this.jobId,
      backendAccepted: backendAccepted ?? this.backendAccepted,
      title: title ?? this.title,
      message: message ?? this.message,
      progress: progress ?? this.progress,
      generationStageIndex: generationStageIndex ?? this.generationStageIndex,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      selectedParameters: selectedParameters ?? this.selectedParameters,
    );
  }
}

class ScanRecoveryService with WidgetsBindingObserver {
  ScanRecoveryService._();

  static final ScanRecoveryService _instance = ScanRecoveryService._();
  static final ValueNotifier<Map<String, ScanRecoveryState>> notifier =
      ValueNotifier(const <String, ScanRecoveryState>{});

  static const String _storagePrefix = 'room_scan_recovery_v4';
  static const Duration _syncInterval = Duration(seconds: 5);
  static const Duration _offlineSyncInterval = Duration(seconds: 20);
  static const Duration _acceptanceGracePeriod = Duration(seconds: 45);

  /// How long to wait before the startup "is anything still generating in
  /// the cloud?" check. Gives AuthGate's own preload time to warm the shared
  /// design cache so this check is usually served from it instead of issuing
  /// a duplicate network fetch of its own.
  static const Duration _startupCloudCheckDelay = Duration(seconds: 5);
  static Duration get acceptanceGracePeriod => _acceptanceGracePeriod;

  static bool _started = false;
  static bool _isNetworkBackoffActive = false;
  static Timer? _syncTimer;
  static AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  static final Set<String> _syncingDesignIds = <String>{};

  static Map<String, ScanRecoveryState> get currentStates => notifier.value;

  static ScanRecoveryState get currentState =>
      _latestState(notifier.value) ?? const ScanRecoveryState.idle();

  static bool get hasPendingJob =>
      notifier.value.values.any((state) => state.isPending);

  static bool get hasRecoverableState => notifier.value.values.any(
    (state) => state.isPending || state.hasTerminalState,
  );

  static ScanRecoveryState? stateForDesign(String? designId) {
    final trimmedDesignId = designId?.trim();
    if (trimmedDesignId == null || trimmedDesignId.isEmpty) return null;
    return notifier.value[trimmedDesignId];
  }

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);

    final restored = await _loadPersistedState();
    notifier.value = const <String, ScanRecoveryState>{};
    await ScanActivityService.restore(
      const ScanActivityState.idle(),
      syncNative: true,
    );

    if (restored.isEmpty) {
      // Nothing persisted locally — the only reason to hit the network is a
      // generation left running in the cloud. Defer that check so it runs
      // off the startup critical path and can reuse the design cache warmed
      // by AuthGate's preload instead of forcing its own fetch.
      unawaited(
        Future<void>.delayed(_startupCloudCheckDelay).then((_) async {
          if (FirebaseAuth.instance.currentUser == null) return;
          if (notifier.value.isNotEmpty) return;
          final cloudOnly = await _loadActiveStateFromCloud();
          if (cloudOnly.isEmpty || notifier.value.isNotEmpty) return;
          await _replaceStates(cloudOnly, syncNative: true);
          unawaited(forceSynchronize());
        }),
      );
      return;
    }

    final cloudRestore = await _restorePersistedStateFromCloud(restored);
    if (!cloudRestore.cloudReached) {
      _scheduleCloudRestoreRetry();
      return;
    }

    await _replaceStates(cloudRestore.states, syncNative: true);

    if (cloudRestore.states.values.any((state) => state.isPending)) {
      unawaited(forceSynchronize());
      return;
    }

    final cloudOnly = await _loadActiveStateFromCloud();
    if (cloudOnly.isNotEmpty) {
      await _replaceStates(cloudOnly, syncNative: true);
      unawaited(forceSynchronize());
    }
  }

  static Future<void> startPendingJob({
    required String designId,
    required Map<String, Object?> selectedParameters,
    String? jobId,
    required String message,
    required int generationStageIndex,
    double progress = 0.08,
    String title = 'Creating your room design',
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;

    final current = stateForDesign(trimmedDesignId);
    final next = ScanRecoveryState(
      status: ScanRecoveryStatus.pending,
      designId: trimmedDesignId,
      jobId: jobId ?? current?.jobId,
      backendAccepted: current?.backendAccepted ?? false,
      title: title,
      message: message,
      progress: progress.clamp(0.0, 1.0),
      generationStageIndex: generationStageIndex.clamp(0, 3),
      startedAt: current?.startedAt ?? DateTime.now(),
      selectedParameters: Map<String, Object?>.from(selectedParameters),
    );
    _log('submission_started designId=$trimmedDesignId');
    await _upsertState(next, syncNative: true);
    _scheduleSync(immediate: false);
  }

  static Future<void> markPendingJobAccepted({
    required String submittingDesignId,
    required String acceptedDesignId,
    String? jobId,
    String? message,
  }) async {
    final fromId = submittingDesignId.trim();
    final toId = acceptedDesignId.trim();
    if (fromId.isEmpty || toId.isEmpty) return;

    final current = stateForDesign(fromId) ?? stateForDesign(toId);
    if (current == null) return;

    _log(
      'submission_accepted designId=$toId '
      'jobId=${jobId ?? current.jobId ?? 'null'} '
      'fromDesignId=$fromId',
    );

    final updated = Map<String, ScanRecoveryState>.from(notifier.value);
    updated.remove(fromId);
    updated[toId] = current.copyWith(
      designId: toId,
      jobId: jobId,
      backendAccepted: true,
      message: message,
      progress: math.max(current.progress, 0.2),
      generationStageIndex: math.max(current.generationStageIndex, 1),
      clearErrorMessage: true,
    );
    await _replaceStates(updated, syncNative: true);
    _syncTimer?.cancel();
  }

  static Future<void> updatePendingJob({
    required String designId,
    String? jobId,
    String? message,
    int? generationStageIndex,
    double? progress,
    bool? backendAccepted,
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final current = stateForDesign(trimmedDesignId);
    if (current == null || !current.isPending) return;

    final next = current.copyWith(
      jobId: jobId,
      message: message,
      generationStageIndex: generationStageIndex?.clamp(0, 3),
      progress: progress == null
          ? null
          : math.max(current.progress, progress.clamp(0.0, 1.0).toDouble()),
      backendAccepted: backendAccepted,
    );
    await _upsertState(next, syncNative: true);
  }

  static Future<void> completePendingJob({
    required String designId,
    String message = 'Open your new room design.',
    bool retainTerminalState = true,
  }) async {
    DesignService.clearCache();
    unawaited(
      DesignService.fetchUserDesigns(
        limit: DesignService.monthlyUsageLimit,
        forceRefresh: true,
      ),
    );

    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final current = stateForDesign(trimmedDesignId);
    if (current == null) return;

    if (!retainTerminalState) {
      await ScanActivityService.notifyUpdate(
        title: 'Your room design is ready',
        message: 'Open your new room design.',
        stage: ScanActivityStage.done,
        progress: 1.0,
        designId: trimmedDesignId,
        designName: _designNameFor(current),
      );
      await _removeDesign(trimmedDesignId, syncNative: true);
      return;
    }

    final next = current.copyWith(
      status: ScanRecoveryStatus.completed,
      backendAccepted: true,
      message: message,
      progress: 1.0,
      generationStageIndex: 3,
      clearErrorMessage: true,
    );
    await _upsertState(next, syncNative: true);
  }

  static Future<void> failPendingJob({
    required String designId,
    required String reason,
    bool retainTerminalState = true,
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final current = stateForDesign(trimmedDesignId);
    if (current == null) return;

    if (!retainTerminalState) {
      await _removeDesign(trimmedDesignId, syncNative: true);
      return;
    }

    final next = current.copyWith(
      status: ScanRecoveryStatus.failed,
      message: reason,
      errorMessage: reason,
      progress: current.progress.clamp(0.0, 1.0),
    );
    await _upsertState(next, syncNative: true);
  }

  static Future<void> cancelPendingJob({
    required String designId,
    String reason = 'Cancelled by user.',
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    if (stateForDesign(trimmedDesignId) == null) return;

    await DesignService.cancelDesignGeneration(
      trimmedDesignId,
      reason: reason,
      scope: 'generation',
    );

    await _removeDesign(trimmedDesignId, syncNative: true);
  }

  static Future<void> clearTerminalState({String? designId}) async {
    if (designId != null) {
      final state = stateForDesign(designId);
      if (state == null || !state.hasTerminalState) return;
      await _removeDesign(designId.trim(), syncNative: true);
      return;
    }

    final next = <String, ScanRecoveryState>{};
    for (final entry in notifier.value.entries) {
      if (!entry.value.hasTerminalState) {
        next[entry.key] = entry.value;
      }
    }
    await _replaceStates(next, syncNative: true);
  }

  static Future<void> clearAll({bool syncNative = true}) async {
    _syncTimer?.cancel();
    _syncTimer = null;
    _syncingDesignIds.clear();
    _isNetworkBackoffActive = false;
    await _replaceStates(
      const <String, ScanRecoveryState>{},
      syncNative: syncNative,
    );
  }

  static Future<ScanRecoveryState?> trackCloudActiveDesign(
    Design design, {
    bool syncNative = true,
  }) async {
    if (!design.isGenerationProcessing) return null;
    final state = _cloudActiveStateFor(design);
    await _upsertState(state, syncNative: syncNative);
    _scheduleSync(immediate: false);
    return state;
  }

  static Future<Design?> forceSynchronize({String? designId}) async {
    final trimmedDesignId = designId?.trim();
    if (trimmedDesignId != null && trimmedDesignId.isNotEmpty) {
      return _synchronizeDesign(trimmedDesignId);
    }

    Design? recovered;
    final pendingDesignIds = notifier.value.values
        .where((state) => state.isPending)
        .map((state) => state.designId)
        .toList(growable: false);
    for (final pendingDesignId in pendingDesignIds) {
      recovered = await _synchronizeDesign(pendingDesignId) ?? recovered;
    }
    return recovered;
  }

  static Future<Design?> _synchronizeDesign(String designId) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return null;
    final current = stateForDesign(trimmedDesignId);
    if (current == null || !current.isPending) return null;
    if (_syncingDesignIds.contains(trimmedDesignId)) return null;

    _syncingDesignIds.add(trimmedDesignId);
    try {
      if (!current.backendAccepted &&
          !_hasExceededAcceptanceGracePeriod(current)) {
        final next = current.copyWith(
          message: 'Waiting for the server to accept your design request...',
          progress: math.max(current.progress, 0.12),
        );
        await _upsertState(next, syncNative: true);
        return null;
      }

      final lookup = await DesignService.getDesignStatusLookup(trimmedDesignId);
      final snapshot = lookup.snapshot;

      if (lookup.networkUnavailable) {
        final next = current.copyWith(
          message: current.backendAccepted
              ? 'Network is unavailable. Waiting to reconnect and resume safely...'
              : 'Checking whether your request reached the server...',
          progress: math.max(current.progress, 0.18),
        );
        await _upsertState(next, syncNative: true);
        _isNetworkBackoffActive = true;
        return null;
      }

      _isNetworkBackoffActive = false;

      if (lookup.notFound) {
        _log('cloud_not_found_clearing_local designId=$trimmedDesignId');
        await _removeDesign(trimmedDesignId, syncNative: true);
        return null;
      }

      if (snapshot != null) {
        final accepted =
            snapshot.generationRecordExists || current.backendAccepted;

        if (snapshot.isCancelled) {
          await _removeDesign(trimmedDesignId, syncNative: true);
          return null;
        }

        if (snapshot.isCompleted && snapshot.hasPreview) {
          final design =
              await DesignService.getAuthoritativeDesign(trimmedDesignId) ??
              (await DesignService.fetchUserDesigns(
                limit: 20,
                forceRefresh: true,
              )).firstWhere(
                (item) => item.id == trimmedDesignId,
                orElse: () => Design(
                  id: snapshot.designId,
                  roomType:
                      current.selectedParameters['Room']?.toString() ??
                      'Unknown',
                  style:
                      current.selectedParameters['Style']?.toString() ??
                      'Unknown',
                  budget:
                      current.selectedParameters['Budget']?.toString() ?? '\$',
                  generationStatus: snapshot.generationStatus,
                  generationError: snapshot.generationError,
                  modelUrl: snapshot.modelUrl,
                  threeDStatus: snapshot.threeDStatus,
                  createdAt: current.startedAt ?? DateTime.now(),
                  thumbnailUrl: snapshot.thumbnailUrl,
                ),
              );
          await completePendingJob(
            designId: trimmedDesignId,
            message: 'Design recovered. Opening results...',
            retainTerminalState: true,
          );
          return design;
        }

        if (snapshot.isFailed) {
          await failPendingJob(
            designId: trimmedDesignId,
            reason:
                snapshot.generationError ??
                'Design generation failed. Open the app to retry.',
            retainTerminalState: true,
          );
          return null;
        }

        if (snapshot.isProcessing || accepted) {
          final next = current.copyWith(
            backendAccepted: accepted,
            jobId: snapshot.generationJobId ?? current.jobId,
            message: _pendingMessageFor(snapshot, current.message),
            progress: math.max(
              current.progress,
              _progressForProcessingSnapshot(snapshot),
            ),
            generationStageIndex: math.max(current.generationStageIndex, 1),
          );
          await _upsertState(next, syncNative: true);
          return null;
        }
      }

      if (lookup.requestFailed) {
        _isNetworkBackoffActive = true;
        _scheduleSync(immediate: false);
        return null;
      }

      if (!_hasExceededAcceptanceGracePeriod(current)) {
        final next = current.copyWith(
          message: 'Checking whether your request reached the server...',
          progress: math.max(current.progress, 0.12),
        );
        await _upsertState(next, syncNative: true);
        return null;
      }

      await failPendingJob(
        designId: trimmedDesignId,
        reason:
            'We couldn\'t confirm that your room upload reached the server before the app closed. Please retry.',
        retainTerminalState: true,
      );
      return null;
    } catch (error) {
      if (DesignService.isTransientNetworkError(error)) {
        final next = current.copyWith(
          message: current.backendAccepted
              ? 'Network is unavailable. Waiting to reconnect and resume safely...'
              : 'Checking whether your request reached the server...',
          progress: math.max(current.progress, 0.18),
        );
        await _upsertState(next, syncNative: true);
        _isNetworkBackoffActive = true;
        return null;
      }
      rethrow;
    } finally {
      _syncingDesignIds.remove(trimmedDesignId);
      _scheduleSync(immediate: false);
    }
  }

  static Future<_CloudRestoreResult> _restorePersistedStateFromCloud(
    Map<String, ScanRecoveryState> restored,
  ) async {
    var cloudReached = false;
    final next = <String, ScanRecoveryState>{};

    for (final state in restored.values) {
      final lookup = await DesignService.getDesignStatusLookup(state.designId);

      if (lookup.networkUnavailable || lookup.requestFailed) {
        continue;
      }

      cloudReached = true;
      if (lookup.notFound) {
        _log(
          'startup_cloud_not_found_clearing_local designId=${state.designId}',
        );
        continue;
      }

      final snapshot = lookup.snapshot;
      if (snapshot == null || snapshot.isCancelled) continue;

      final accepted = snapshot.generationRecordExists || state.backendAccepted;
      if (snapshot.isCompleted && snapshot.hasPreview) {
        next[state.designId] = state.copyWith(
          status: ScanRecoveryStatus.completed,
          backendAccepted: true,
          message: 'Design is ready. Opening results...',
          progress: 1.0,
          generationStageIndex: 3,
          clearErrorMessage: true,
        );
        continue;
      }

      if (snapshot.isFailed) {
        final message =
            snapshot.generationError ??
            'Design generation failed. Open the app to retry.';
        next[state.designId] = state.copyWith(
          status: ScanRecoveryStatus.failed,
          backendAccepted: accepted,
          message: message,
          errorMessage: message,
          progress: state.progress.clamp(0.0, 1.0),
        );
        continue;
      }

      if (snapshot.isProcessing || accepted) {
        next[state.designId] = state.copyWith(
          status: ScanRecoveryStatus.pending,
          backendAccepted: accepted,
          jobId: snapshot.generationJobId ?? state.jobId,
          message: _pendingMessageFor(snapshot, state.message),
          progress: math.max(
            state.progress,
            _progressForProcessingSnapshot(snapshot),
          ),
          generationStageIndex: math.max(state.generationStageIndex, 1),
          clearErrorMessage: true,
        );
      }
    }

    return _CloudRestoreResult(states: next, cloudReached: cloudReached);
  }

  static Future<Map<String, ScanRecoveryState>>
  _loadActiveStateFromCloud() async {
    // Served from the shared design cache when it's fresh (e.g. right after
    // AuthGate's preload) — forcing a refresh here duplicated that fetch on
    // every cold start.
    final designs = await DesignService.fetchUserDesigns(limit: 20);
    final activeDesigns = designs
        .where((design) => design.isGenerationProcessing)
        .toList(growable: false);
    if (activeDesigns.isEmpty) return const <String, ScanRecoveryState>{};

    activeDesigns.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final states = <String, ScanRecoveryState>{};
    for (final design in activeDesigns) {
      states[design.id] = _cloudActiveStateFor(design);
    }
    return states;
  }

  static ScanRecoveryState _cloudActiveStateFor(Design design) {
    final sourceImageUrl = (design.sourceImageUrl ?? '').trim().isNotEmpty
        ? design.sourceImageUrl!.trim()
        : ((design.threeDSourceImage ?? '').trim().isNotEmpty
              ? design.threeDSourceImage!.trim()
              : null);

    return ScanRecoveryState(
      status: ScanRecoveryStatus.pending,
      designId: design.id,
      backendAccepted: true,
      title: 'Creating your room design',
      message: _cloudActiveMessageFor(design),
      progress: _cloudActiveProgressFor(design),
      generationStageIndex: _cloudActiveStageIndexFor(design),
      startedAt: design.generationRequestedAt ?? design.createdAt,
      selectedParameters: {
        'Room': design.roomType,
        'Style': design.style,
        'Budget': design.budget,
        'OriginalImageUrl': ?sourceImageUrl,
        if ((design.scaleOfChange ?? '').trim().isNotEmpty)
          'Change level': design.scaleOfChange!.trim(),
        if ((design.customName ?? '').trim().isNotEmpty)
          'Design': design.customName!.trim(),
      },
    );
  }

  static String _cloudActiveMessageFor(Design design) {
    final status = design.generationStatus?.trim().toLowerCase();
    if (status == 'queued') {
      return 'Your design request is queued. Waiting for generation to start...';
    }
    return 'Your design is still processing in the background...';
  }

  static double _cloudActiveProgressFor(Design design) {
    final status = design.generationStatus?.trim().toLowerCase();
    if (status == 'queued') return 0.2;
    return 0.6;
  }

  static int _cloudActiveStageIndexFor(Design design) {
    final threeDStatus = design.threeDStatus?.trim().toLowerCase();
    if (threeDStatus == 'queued' ||
        threeDStatus == 'processing' ||
        threeDStatus == 'pending' ||
        threeDStatus == 'running' ||
        threeDStatus == 'in_progress') {
      return 2;
    }
    return 1;
  }

  static void _scheduleCloudRestoreRetry() {
    if (_lifecycleState != AppLifecycleState.resumed) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(_offlineSyncInterval, () async {
      final restored = await _loadPersistedState();
      if (restored.isEmpty) return;

      final cloudRestore = await _restorePersistedStateFromCloud(restored);
      if (!cloudRestore.cloudReached) {
        _scheduleCloudRestoreRetry();
        return;
      }

      await _replaceStates(cloudRestore.states, syncNative: true);
      if (cloudRestore.states.values.any((state) => state.isPending)) {
        unawaited(forceSynchronize());
      }
    });
  }

  static Future<void> _upsertState(
    ScanRecoveryState next, {
    required bool syncNative,
  }) async {
    final updated = Map<String, ScanRecoveryState>.from(notifier.value);
    updated[next.designId] = next;
    await _replaceStates(updated, syncNative: syncNative);
  }

  static Future<void> _removeDesign(
    String designId, {
    required bool syncNative,
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final updated = Map<String, ScanRecoveryState>.from(notifier.value);
    updated.remove(trimmedDesignId);
    await _replaceStates(updated, syncNative: syncNative);
    unawaited(OriginalRoomImageCache.delete(trimmedDesignId));
  }

  static Future<void> _replaceStates(
    Map<String, ScanRecoveryState> next, {
    required bool syncNative,
  }) async {
    final previous = notifier.value;
    if (_stateSummary(previous) != _stateSummary(next)) {
      _log(
        'state_replace before=${_stateSummary(previous)} after=${_stateSummary(next)} syncNative=$syncNative',
      );
    }
    notifier.value = Map<String, ScanRecoveryState>.unmodifiable(next);
    await _persistState(notifier.value);
    await _syncActivityState(syncNative: syncNative);
  }

  static String _stateSummary(Map<String, ScanRecoveryState> states) {
    if (states.isEmpty) return 'empty';
    final parts =
        states.values
            .map(
              (state) =>
                  '${state.designId}:${state.status.name}:accepted=${state.backendAccepted}:stage=${state.generationStageIndex}',
            )
            .toList(growable: false)
          ..sort();
    return parts.join('|');
  }

  static Future<void> _syncActivityState({required bool syncNative}) {
    final state = _latestActivityState(notifier.value);
    final activityState = switch (state?.status) {
      null => const ScanActivityState.idle(),
      ScanRecoveryStatus.pending => ScanActivityState(
        isActive: true,
        title: state!.title,
        message: state.message,
        progress: state.progress,
        stage: _activityStageFor(state),
        designId: state.designId,
        designName: _designNameFor(state),
        progressReliable: true,
      ),
      ScanRecoveryStatus.completed => ScanActivityState(
        isActive: false,
        title: state!.title,
        message: state.message,
        progress: 1.0,
        stage: ScanActivityStage.done,
        designId: state.designId,
        designName: _designNameFor(state),
        progressReliable: true,
      ),
      ScanRecoveryStatus.failed => ScanActivityState(
        isActive: false,
        title: state!.title,
        message: state.errorMessage ?? state.message,
        progress: state.progress,
        stage: ScanActivityStage.failed,
        designId: state.designId,
        designName: _designNameFor(state),
        progressReliable: true,
      ),
      ScanRecoveryStatus.idle => const ScanActivityState.idle(),
    };
    return ScanActivityService.restore(activityState, syncNative: syncNative);
  }

  static ScanRecoveryState? _latestActivityState(
    Map<String, ScanRecoveryState> states,
  ) {
    final eligible = states.values
        .where((state) => state.canSurfaceActivity)
        .toList(growable: false);
    if (eligible.isEmpty) return null;
    eligible.sort(
      (a, b) => _sortDate(b.startedAt).compareTo(_sortDate(a.startedAt)),
    );
    return eligible.first;
  }

  // Only ever called for a `.pending` state — the terminal `.completed`/
  // `.failed` cases are mapped by the caller, separately. `generationStageIndex`
  // reaches 3 as soon as the 2D design is generated, well before the 3D
  // background pipeline actually finishes, so it must never resolve to `.done`
  // here — that would render the Live Activity's checkmark/"all complete"
  // state while generation is still genuinely in progress.
  // Maps the backend's real 2D pipeline checkpoints (analysis/furniture
  // search/image generation, reported as a 0-1 fraction) onto the UI's
  // "submitted to handed-off-to-3D" progress band, so the bar advances with
  // actual backend work instead of jumping straight to a flat guess. Falls
  // back to the historical flat value when the backend hasn't reported a
  // checkpoint yet (e.g. mid-flight jobs from before this field existed).
  static double _progressForProcessingSnapshot(DesignStatusSnapshot snapshot) {
    final backendProgress = snapshot.generationProgress;
    if (backendProgress == null) return 0.6;
    return (0.2 + backendProgress * 0.65).clamp(0.0, 1.0);
  }

  static ScanActivityStage _activityStageFor(ScanRecoveryState state) {
    return state.generationStageIndex >= 2
        ? ScanActivityStage.generating3D
        : ScanActivityStage.generating2D;
  }

  static String? _designNameFor(ScanRecoveryState state) {
    final customName = state.selectedParameters['Design']?.toString().trim();
    if (customName != null && customName.isNotEmpty) return customName;

    final style = state.selectedParameters['Style']?.toString().trim();
    final room = state.selectedParameters['Room']?.toString().trim();
    if (style != null && style.isNotEmpty && room != null && room.isNotEmpty) {
      return '$style $room';
    }
    if (room != null && room.isNotEmpty) return room;
    return null;
  }

  static String _pendingMessageFor(
    DesignStatusSnapshot snapshot,
    String fallback,
  ) {
    if (snapshot.generationStatus?.trim().toLowerCase() == 'queued') {
      return 'Your design request is queued. Waiting for generation to start...';
    }
    if (snapshot.isProcessing) {
      return 'Your design is still processing in the background...';
    }
    if ((snapshot.modelUrl ?? '').isNotEmpty) {
      return 'Design is ready. Preparing results...';
    }
    return fallback.isEmpty
        ? 'Your design is still processing in the background...'
        : fallback;
  }

  static bool _hasExceededAcceptanceGracePeriod(ScanRecoveryState state) {
    final startedAt = state.startedAt;
    if (startedAt == null) return true;
    return DateTime.now().difference(startedAt) >= _acceptanceGracePeriod;
  }

  static Future<void> _persistState(
    Map<String, ScanRecoveryState> states,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = <String, dynamic>{};
    for (final entry in states.entries) {
      final state = entry.value;
      if (!state.isPending) continue;
      final pointer = PendingDesignGenerationPointer(
        designId: state.designId,
        jobId: state.jobId,
        startedAt: state.startedAt ?? DateTime.now(),
        progress: state.progress,
        generationStageIndex: state.generationStageIndex,
        backendAccepted: state.backendAccepted,
        selectedParameters: state.selectedParameters,
      );
      payload[entry.key] = pointer.toJson();
    }

    if (payload.isEmpty) {
      await prefs.remove(_keyForCurrentUser());
      return;
    }
    await prefs.setString(_keyForCurrentUser(), jsonEncode(payload));
  }

  static Future<Map<String, ScanRecoveryState>> _loadPersistedState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyForCurrentUser());
    if (raw == null || raw.trim().isEmpty) return const {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};

      final restored = <String, ScanRecoveryState>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final pointer = PendingDesignGenerationPointer.fromJson(
          Map<String, dynamic>.from(entry.value),
        );
        if (pointer == null) continue;
        restored[pointer.designId] = ScanRecoveryState(
          status: ScanRecoveryStatus.pending,
          designId: pointer.designId,
          jobId: pointer.jobId,
          backendAccepted: pointer.backendAccepted,
          title: 'Creating your room design',
          message: 'Restoring your design status from the cloud...',
          progress: math.max(pointer.progress, 0.05),
          generationStageIndex: pointer.generationStageIndex,
          startedAt: pointer.startedAt,
          selectedParameters: pointer.selectedParameters,
        );
      }
      return restored;
    } catch (_) {
      await prefs.remove(_keyForCurrentUser());
      return const {};
    }
  }

  static String _keyForCurrentUser() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
    return '$_storagePrefix:$uid';
  }

  static ScanRecoveryState? _latestState(
    Map<String, ScanRecoveryState> states,
  ) {
    final values = states.values.toList(growable: false);
    if (values.isEmpty) return null;
    values.sort(
      (a, b) => _sortDate(b.startedAt).compareTo(_sortDate(a.startedAt)),
    );
    return values.first;
  }

  static DateTime _sortDate(DateTime? value) =>
      value ?? DateTime.fromMillisecondsSinceEpoch(0);

  static void _scheduleSync({required bool immediate}) {
    _syncTimer?.cancel();
    if (!notifier.value.values.any((state) => state.isPending)) return;
    if (_lifecycleState != AppLifecycleState.resumed) return;

    final pendingStates = notifier.value.values
        .where((state) => state.isPending)
        .toList(growable: false);
    final hasAcceptedState = pendingStates.any(
      (state) => state.backendAccepted,
    );
    final hasGraceExpiredState = pendingStates.any(
      _hasExceededAcceptanceGracePeriod,
    );
    if (immediate && (hasAcceptedState || hasGraceExpiredState)) {
      unawaited(forceSynchronize());
      return;
    }

    Duration delay;
    if (!hasAcceptedState && !hasGraceExpiredState) {
      final now = DateTime.now();
      final nextProbeAt = pendingStates
          .map((state) => (state.startedAt ?? now).add(_acceptanceGracePeriod))
          .reduce((a, b) => a.isBefore(b) ? a : b);
      delay = nextProbeAt.difference(now);
      if (delay.isNegative || delay == Duration.zero) {
        delay = const Duration(seconds: 1);
      }
    } else {
      delay = _isNetworkBackoffActive ? _offlineSyncInterval : _syncInterval;
    }
    _syncTimer = Timer(delay, () {
      unawaited(forceSynchronize());
    });
  }

  static void _log(String message) {
    debugPrint('[ScanRecoveryService] $message');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      _scheduleSync(immediate: true);
      return;
    }
    _syncTimer?.cancel();
  }
}

class _CloudRestoreResult {
  final Map<String, ScanRecoveryState> states;
  final bool cloudReached;

  const _CloudRestoreResult({required this.states, required this.cloudReached});
}
