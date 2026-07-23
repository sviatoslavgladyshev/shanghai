import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'authoritative_generation_models.dart';
import 'design_service.dart';
import 'design_status_poll_hub.dart';
import 'scan_activity_service.dart';

enum ThreeDGenerationRecoveryStatus { idle, pending, completed, failed }

class ThreeDGenerationRecoveryState {
  final ThreeDGenerationRecoveryStatus status;
  final String designId;
  final String? jobId;
  final bool backendAccepted;
  final String? requestedImageSource;
  final String message;
  final String? errorMessage;
  final DateTime? startedAt;

  const ThreeDGenerationRecoveryState({
    required this.status,
    required this.designId,
    this.jobId,
    required this.backendAccepted,
    this.requestedImageSource,
    required this.message,
    this.errorMessage,
    this.startedAt,
  });

  const ThreeDGenerationRecoveryState.idle()
    : this(
        status: ThreeDGenerationRecoveryStatus.idle,
        designId: '',
        jobId: null,
        backendAccepted: false,
        message: '',
      );

  bool get isPending => status == ThreeDGenerationRecoveryStatus.pending;
  bool get isCompleted => status == ThreeDGenerationRecoveryStatus.completed;
  bool get isFailed => status == ThreeDGenerationRecoveryStatus.failed;
  bool get hasTerminalState => isCompleted || isFailed;
  bool get canSurfaceBackgroundUi => isPending && backendAccepted;

  ThreeDGenerationRecoveryState copyWith({
    ThreeDGenerationRecoveryStatus? status,
    String? designId,
    String? jobId,
    bool? backendAccepted,
    String? requestedImageSource,
    bool clearRequestedImageSource = false,
    String? message,
    String? errorMessage,
    bool clearErrorMessage = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
  }) {
    return ThreeDGenerationRecoveryState(
      status: status ?? this.status,
      designId: designId ?? this.designId,
      jobId: jobId ?? this.jobId,
      backendAccepted: backendAccepted ?? this.backendAccepted,
      requestedImageSource: clearRequestedImageSource
          ? null
          : (requestedImageSource ?? this.requestedImageSource),
      message: message ?? this.message,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
    );
  }
}

class ThreeDGenerationRecoveryService with WidgetsBindingObserver {
  ThreeDGenerationRecoveryService._();

  static final ThreeDGenerationRecoveryService _instance =
      ThreeDGenerationRecoveryService._();
  static final ValueNotifier<Map<String, ThreeDGenerationRecoveryState>>
  notifier = ValueNotifier(const <String, ThreeDGenerationRecoveryState>{});

  static const String _storagePrefix = 'three_d_generation_recovery_v3';
  static const Duration _acceptanceGracePeriod = Duration(seconds: 30);

  static bool _started = false;
  static final Set<String> _syncingDesignIds = <String>{};

  // One shared poll subscription per pending design. DesignStatusPollHub
  // owns the timer, offline backoff, and lifecycle pausing — and the status
  // lookups it triggers are shared with every other subscriber of the same
  // design (e.g. the result screen), so there is a single GET per tick.
  static final Map<String, StreamSubscription<DesignStatusLookup>>
  _statusSubscriptions = {};

  static Map<String, ThreeDGenerationRecoveryState> get currentStates =>
      notifier.value;

  static ThreeDGenerationRecoveryState get currentState =>
      _latestState(notifier.value) ??
      const ThreeDGenerationRecoveryState.idle();

  static List<ThreeDGenerationRecoveryState> get visiblePendingStates =>
      notifier.value.values
          .where((state) => state.canSurfaceBackgroundUi)
          .toList(growable: false)
        ..sort(
          (a, b) => _sortDate(b.startedAt).compareTo(_sortDate(a.startedAt)),
        );

  static ThreeDGenerationRecoveryState? stateForDesign(String? designId) {
    final trimmedDesignId = designId?.trim();
    if (trimmedDesignId == null || trimmedDesignId.isEmpty) return null;
    return notifier.value[trimmedDesignId];
  }

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);

    final restored = await _loadPersistedState();
    if (restored.isEmpty) return;
    notifier.value = restored;
    _syncStatusSubscriptions();
    if (restored.values.any((state) => state.isPending)) {
      unawaited(forceSynchronize());
    }
  }

  static Future<void> startPendingGeneration({
    required String designId,
    String? jobId,
    String? requestedImageSource,
    String message =
        'Preparing 3D generation. Keep the app open until it starts...',
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    DesignService.invalidateStatusLookup(trimmedDesignId);

    final current = stateForDesign(trimmedDesignId);
    final next = ThreeDGenerationRecoveryState(
      status: ThreeDGenerationRecoveryStatus.pending,
      designId: trimmedDesignId,
      jobId: jobId ?? current?.jobId,
      backendAccepted: current?.backendAccepted ?? false,
      requestedImageSource:
          requestedImageSource ?? current?.requestedImageSource,
      message: message,
      startedAt: current?.startedAt ?? DateTime.now(),
    );
    await _upsertState(next);
    _scheduleSync(immediate: false);
  }

  static Future<void> updatePendingGeneration({
    required String designId,
    String? jobId,
    String? requestedImageSource,
    String? message,
    bool? backendAccepted,
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;

    final current = stateForDesign(trimmedDesignId);
    if (current == null) {
      await startPendingGeneration(
        designId: trimmedDesignId,
        requestedImageSource: requestedImageSource,
        message:
            message ?? '3D generation is still running in the background...',
      );
      return;
    }

    await _upsertState(
      current.copyWith(
        status: ThreeDGenerationRecoveryStatus.pending,
        jobId: jobId,
        requestedImageSource: requestedImageSource,
        message: message,
        backendAccepted: backendAccepted,
        clearErrorMessage: true,
      ),
    );
  }

  static Future<void> clearAll() async {
    final subscriptions = _statusSubscriptions.values.toList(growable: false);
    _statusSubscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    _syncingDesignIds.clear();
    notifier.value = const <String, ThreeDGenerationRecoveryState>{};

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyForCurrentUser());
  }

  static Future<void> completePendingGeneration({
    required String designId,
    String message = '3D view is ready.',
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
        title: '3D view ready',
        message: message,
        stage: ScanActivityStage.done,
        progress: 1.0,
      );
      await _removeDesign(trimmedDesignId);
      return;
    }

    await _upsertState(
      current.copyWith(
        status: ThreeDGenerationRecoveryStatus.completed,
        backendAccepted: true,
        message: message,
        clearErrorMessage: true,
      ),
    );
    await ScanActivityService.notifyUpdate(
      title: '3D view ready',
      message: message,
      stage: ScanActivityStage.done,
      progress: 1.0,
    );
  }

  static Future<void> failPendingGeneration({
    required String designId,
    required String reason,
    bool retainTerminalState = true,
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final current = stateForDesign(trimmedDesignId);
    if (current == null) return;

    if (!retainTerminalState) {
      await _removeDesign(trimmedDesignId);
      return;
    }

    await _upsertState(
      current.copyWith(
        status: ThreeDGenerationRecoveryStatus.failed,
        message: reason,
        errorMessage: reason,
      ),
    );
  }

  static Future<bool> cancelPendingGeneration({
    required String designId,
    String reason = '3D generation cancelled by user.',
  }) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) {
      return false;
    }

    final cancelled = await DesignService.cancelDesignGeneration(
      trimmedDesignId,
      reason: reason,
      scope: 'three_d',
    );

    await _removeDesign(trimmedDesignId);
    DesignService.clearCache();
    unawaited(
      DesignService.fetchUserDesigns(
        limit: DesignService.monthlyUsageLimit,
        forceRefresh: true,
      ),
    );

    return cancelled;
  }

  static Future<void> clearTerminalState({String? designId}) async {
    if (designId != null) {
      final state = stateForDesign(designId);
      if (state == null || !state.hasTerminalState) return;
      await _removeDesign(designId.trim());
      return;
    }

    final next = <String, ThreeDGenerationRecoveryState>{};
    for (final entry in notifier.value.entries) {
      if (!entry.value.hasTerminalState) {
        next[entry.key] = entry.value;
      }
    }
    await _replaceStates(next);
  }

  static Future<DesignStatusSnapshot?> forceSynchronize({
    String? designId,
  }) async {
    final trimmedDesignId = designId?.trim();
    if (trimmedDesignId != null && trimmedDesignId.isNotEmpty) {
      return _synchronizeDesign(trimmedDesignId);
    }

    DesignStatusSnapshot? lastSnapshot;
    final pendingDesignIds = notifier.value.values
        .where((state) => state.isPending)
        .map((state) => state.designId)
        .toList(growable: false);
    for (final pendingDesignId in pendingDesignIds) {
      lastSnapshot = await _synchronizeDesign(pendingDesignId) ?? lastSnapshot;
    }
    return lastSnapshot;
  }

  static Future<DesignStatusSnapshot?> _synchronizeDesign(
    String designId,
  ) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return null;
    final current = stateForDesign(trimmedDesignId);
    if (current == null || !current.isPending) return null;
    if (_syncingDesignIds.contains(trimmedDesignId)) return null;

    _syncingDesignIds.add(trimmedDesignId);
    try {
      final lookup = await DesignService.getDesignStatusLookup(trimmedDesignId);
      final snapshot = lookup.snapshot;

      if (lookup.networkUnavailable) {
        await updatePendingGeneration(
          designId: trimmedDesignId,
          message: current.backendAccepted
              ? 'Network is unavailable. Retrying 3D status shortly...'
              : 'Checking whether 3D generation started...',
          backendAccepted: current.backendAccepted,
        );
        // The shared poll hub applies its own offline backoff.
        return null;
      }

      if (snapshot != null) {
        final accepted =
            snapshot.threeDRequestRecorded || current.backendAccepted;

        if (snapshot.isThreeDReady) {
          await completePendingGeneration(
            designId: trimmedDesignId,
            message: '3D view is ready.',
            retainTerminalState: true,
          );
          return snapshot;
        }

        if (snapshot.isThreeDFailed) {
          final status = snapshot.threeDStatus?.trim().toLowerCase();
          if (status == 'cancelled') {
            await _removeDesign(trimmedDesignId);
          } else {
            await failPendingGeneration(
              designId: trimmedDesignId,
              reason:
                  snapshot.threeDLastError ??
                  '3D generation failed. Your 2D design is still available.',
              retainTerminalState: true,
            );
          }
          return snapshot;
        }

        if (snapshot.isThreeDPending || accepted) {
          await updatePendingGeneration(
            designId: trimmedDesignId,
            jobId: snapshot.threeDJobId ?? current.jobId,
            message: _pendingMessageFor(snapshot, accepted: accepted),
            backendAccepted: accepted,
          );
          return snapshot;
        }
      }

      if (!_hasExceededAcceptanceGracePeriod(current) || lookup.requestFailed) {
        await updatePendingGeneration(
          designId: trimmedDesignId,
          message: lookup.requestFailed
              ? 'Restoring 3D status from the server...'
              : 'Checking whether 3D generation started...',
          backendAccepted: current.backendAccepted,
        );
        return snapshot;
      }

      await failPendingGeneration(
        designId: trimmedDesignId,
        reason:
            'We couldn\'t confirm that 3D generation started. Please try again.',
        retainTerminalState: true,
      );
      return snapshot;
    } finally {
      _syncingDesignIds.remove(trimmedDesignId);
      _scheduleSync(immediate: false);
    }
  }

  static String _pendingMessageFor(
    DesignStatusSnapshot snapshot, {
    required bool accepted,
  }) {
    if (!accepted) {
      return 'Checking whether 3D generation started...';
    }

    if (snapshot.threeDStatus?.trim().toLowerCase() == 'queued') {
      return '3D generation is queued and will continue in the background...';
    }
    return '3D generation is still running in the background...';
  }

  static bool _hasExceededAcceptanceGracePeriod(
    ThreeDGenerationRecoveryState state,
  ) {
    final startedAt = state.startedAt;
    if (startedAt == null) return true;
    return DateTime.now().difference(startedAt) >= _acceptanceGracePeriod;
  }

  static Future<void> _upsertState(ThreeDGenerationRecoveryState next) async {
    final updated = Map<String, ThreeDGenerationRecoveryState>.from(
      notifier.value,
    );
    updated[next.designId] = next;
    await _replaceStates(updated);
  }

  static Future<void> _removeDesign(String designId) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) return;
    final updated = Map<String, ThreeDGenerationRecoveryState>.from(
      notifier.value,
    );
    updated.remove(trimmedDesignId);
    await _replaceStates(updated);
  }

  static Future<void> _replaceStates(
    Map<String, ThreeDGenerationRecoveryState> next,
  ) async {
    notifier.value = Map<String, ThreeDGenerationRecoveryState>.unmodifiable(
      next,
    );
    _syncStatusSubscriptions();
    await _persistState(notifier.value);
  }

  /// Keeps exactly one hub subscription per pending design: new pending
  /// designs get subscribed (which starts the shared poll loop), designs
  /// that left the pending set get unsubscribed (which stops it when nobody
  /// else is watching).
  static void _syncStatusSubscriptions() {
    final pendingIds = notifier.value.values
        .where((state) => state.isPending)
        .map((state) => state.designId)
        .toSet();

    final stale = _statusSubscriptions.keys
        .where((designId) => !pendingIds.contains(designId))
        .toList(growable: false);
    for (final designId in stale) {
      unawaited(_statusSubscriptions.remove(designId)?.cancel());
    }

    for (final designId in pendingIds) {
      _statusSubscriptions.putIfAbsent(
        designId,
        () => DesignStatusPollHub.watch(
          designId,
        ).listen((_) => unawaited(_synchronizeDesign(designId))),
      );
    }
  }

  static Future<void> _persistState(
    Map<String, ThreeDGenerationRecoveryState> states,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = <String, dynamic>{};
    for (final entry in states.entries) {
      final state = entry.value;
      if (!state.isPending) continue;
      final pointer = PendingThreeDGenerationPointer(
        designId: state.designId,
        jobId: state.jobId,
        requestedImageSource: state.requestedImageSource,
        startedAt: state.startedAt ?? DateTime.now(),
      );
      payload[entry.key] = pointer.toJson();
    }

    if (payload.isEmpty) {
      await prefs.remove(_keyForCurrentUser());
      return;
    }
    await prefs.setString(_keyForCurrentUser(), jsonEncode(payload));
  }

  static Future<Map<String, ThreeDGenerationRecoveryState>>
  _loadPersistedState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyForCurrentUser());
    if (raw == null || raw.trim().isEmpty) return const {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};

      final restored = <String, ThreeDGenerationRecoveryState>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final pointer = PendingThreeDGenerationPointer.fromJson(
          Map<String, dynamic>.from(entry.value),
        );
        if (pointer == null) continue;
        restored[pointer.designId] = ThreeDGenerationRecoveryState(
          status: ThreeDGenerationRecoveryStatus.pending,
          designId: pointer.designId,
          jobId: pointer.jobId,
          backendAccepted: false,
          requestedImageSource: pointer.requestedImageSource,
          message: 'Restoring 3D status from the cloud...',
          startedAt: pointer.startedAt,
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

  static ThreeDGenerationRecoveryState? _latestState(
    Map<String, ThreeDGenerationRecoveryState> states,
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
    // The shared poll hub owns the recurring timer (and pauses it while the
    // app is backgrounded); this only reconciles subscriptions and, when
    // asked, forces an immediate status check.
    _syncStatusSubscriptions();
    if (immediate) {
      unawaited(forceSynchronize());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Background pausing is handled by DesignStatusPollHub; on resume, run
    // an immediate status check for anything still pending.
    if (state == AppLifecycleState.resumed) {
      _scheduleSync(immediate: true);
    }
  }
}
