import 'dart:io' show Platform;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ValueNotifier, debugPrint;

import 'room_generation_orchestrator.dart';

enum ScanActivityStage { idle, generating2D, generating3D, done, failed }

class ScanActivityState {
  final bool isActive;
  final String title;
  final String message;
  final double progress;
  final ScanActivityStage stage;
  final String? designId;
  final String? designName;
  final bool progressReliable;

  const ScanActivityState({
    required this.isActive,
    required this.title,
    required this.message,
    required this.progress,
    required this.stage,
    this.designId,
    this.designName,
    this.progressReliable = false,
  });

  const ScanActivityState.idle()
    : this(
        isActive: false,
        title: 'Room Scan',
        message: '',
        progress: 0,
        stage: ScanActivityStage.idle,
        designId: null,
        designName: null,
        progressReliable: false,
      );

  ScanActivityState copyWith({
    bool? isActive,
    String? title,
    String? message,
    double? progress,
    ScanActivityStage? stage,
    String? designId,
    String? designName,
    bool? progressReliable,
  }) {
    return ScanActivityState(
      isActive: isActive ?? this.isActive,
      title: title ?? this.title,
      message: message ?? this.message,
      progress: progress ?? this.progress,
      stage: stage ?? this.stage,
      designId: designId ?? this.designId,
      designName: designName ?? this.designName,
      progressReliable: progressReliable ?? this.progressReliable,
    );
  }

  bool get hasWidget => stage != ScanActivityStage.idle;

  String get statusLabel {
    switch (stage) {
      case ScanActivityStage.generating2D:
        return 'Designing';
      case ScanActivityStage.generating3D:
        return 'Finalizing';
      case ScanActivityStage.done:
        return 'Completed';
      case ScanActivityStage.failed:
        return 'Failed';
      case ScanActivityStage.idle:
        return 'Idle';
    }
  }
}

class ScanActivityService {
  ScanActivityService._();

  static const MethodChannel _channel = MethodChannel(
    'com.ateno/scan_live_activity',
  );

  static final ValueNotifier<ScanActivityState> notifier = ValueNotifier(
    const ScanActivityState.idle(),
  );
  static bool _nativeActivityStarted = false;
  static ScanActivityState? _queuedNotifierValue;
  static bool _notifierFlushScheduled = false;

  static void _setNotifierValueSafely(ScanActivityState value) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    // Only write directly when the scheduler is completely idle — any frame
    // phase (transient, persistent, mid-microtasks, post-frame callbacks) can
    // trigger a build, causing "setState() called during build" if a
    // ValueListenableBuilder reacts to the notification synchronously.
    if (phase == SchedulerPhase.idle) {
      notifier.value = value;
      return;
    }

    _queuedNotifierValue = value;
    if (_notifierFlushScheduled) return;
    _notifierFlushScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifierFlushScheduled = false;
      final pending = _queuedNotifierValue;
      _queuedNotifierValue = null;
      if (pending == null) return;
      notifier.value = pending;
    });
  }

  static Future<void> start({
    String title = 'Creating your room design',
    String message = 'Preparing your room',
    double progress = 0.05,
    String? designId,
    String? designName,
    bool progressReliable = false,
  }) async {
    final normalized = progress.clamp(0.0, 1.0);
    _setNotifierValueSafely(
      ScanActivityState(
        isActive: true,
        title: title,
        message: message,
        progress: normalized,
        stage: ScanActivityStage.generating2D,
        designId: designId,
        designName: designName,
        progressReliable: progressReliable,
      ),
    );
    _nativeActivityStarted = true;
    await _invokeNative(
      'start',
      message: message,
      progress: normalized,
      stage: ScanActivityStage.generating2D,
      title: title,
      designId: designId,
      designName: designName,
      progressReliable: progressReliable,
    );
  }

  static Future<void> restore(
    ScanActivityState state, {
    bool syncNative = false,
  }) async {
    _setNotifierValueSafely(state);
    if (!syncNative || (!Platform.isIOS && !Platform.isAndroid)) return;

    if (!state.hasWidget) {
      await _invokeNative(
        'end',
        message: '',
        progress: 0,
        stage: ScanActivityStage.idle,
        title: state.title,
      );
      _nativeActivityStarted = false;
      return;
    }

    if (!state.isActive) {
      final isDone = state.stage == ScanActivityStage.done;
      // A completed activity must keep persisting (not be torn down) until the
      // user opens the design or dismisses it, so a restore for "done" only
      // refreshes the completed visual state; failed/idle states still end it.
      await _invokeNative(
        isDone ? 'complete' : 'end',
        message: state.message,
        progress: isDone ? 1.0 : state.progress.clamp(0.0, 1.0),
        stage: state.stage,
        title: state.title,
        designId: state.designId,
        designName: state.designName,
        progressReliable: isDone ? true : state.progressReliable,
      );
      _nativeActivityStarted = isDone;

      if (isDone || state.stage == ScanActivityStage.failed) {
        await _invokeNative(
          'notify',
          message: state.message,
          progress: isDone ? 1.0 : state.progress.clamp(0.0, 1.0),
          stage: state.stage,
          title: state.title,
          designId: state.designId,
          designName: state.designName,
          progressReliable: isDone ? true : state.progressReliable,
        );
      }
      return;
    }

    final method = _nativeActivityStarted ? 'update' : 'start';
    _nativeActivityStarted = true;

    await _invokeNative(
      method,
      message: state.message,
      progress: state.progress.clamp(0.0, 1.0),
      stage: state.stage,
      title: state.title,
      designId: state.designId,
      designName: state.designName,
      progressReliable: state.progressReliable,
    );
  }

  static Future<void> update({
    String? message,
    double? progress,
    ScanActivityStage? stage,
    bool? progressReliable,
  }) async {
    final current = notifier.value;
    if (!current.isActive) return;

    final next = current.copyWith(
      message: message,
      progress: progress?.clamp(0.0, 1.0),
      stage: stage,
      progressReliable: progressReliable,
    );
    _setNotifierValueSafely(next);
    await _invokeNative(
      'update',
      message: next.message,
      progress: next.progress,
      stage: next.stage,
      title: next.title,
      designId: next.designId,
      designName: next.designName,
      progressReliable: next.progressReliable,
    );
  }

  static Future<void> updateStage(RoomGenerationStage stage) async {
    switch (stage) {
      case RoomGenerationStage.generating2D:
        await update(
          stage: ScanActivityStage.generating2D,
          progress: 0.2,
          message: 'Preparing your room',
        );
        break;
      case RoomGenerationStage.generated2D:
        await update(
          stage: ScanActivityStage.generating2D,
          progress: 0.56,
          message: 'Generating your new look',
        );
        break;
      case RoomGenerationStage.generating3DBackground:
        await update(
          stage: ScanActivityStage.generating3D,
          progress: 0.72,
          message: 'Finalizing your design',
        );
        break;
      case RoomGenerationStage.done3D:
        await complete(message: 'Open your new room design.');
        break;
      case RoomGenerationStage.failed2D:
        await fail(message: 'Your original room is saved. Try again.');
        break;
      case RoomGenerationStage.failed3DNonBlocking:
        await complete(message: 'Open your new room design.');
        break;
      case RoomGenerationStage.idle:
        break;
    }
  }

  /// Marks generation as successfully done. The native Live Activity is left
  /// running in its completed state (no spinner/percentage) so it stays
  /// visible until the user opens the design or dismisses it — see
  /// [dismissCompleted]. Exactly one completion notification is sent; the
  /// native side dedups repeats for the same design.
  static Future<void> complete({
    String message = 'Open your new room design.',
  }) async {
    final current = notifier.value;
    _setNotifierValueSafely(
      current.copyWith(
        isActive: false,
        message: message,
        progress: 1.0,
        stage: ScanActivityStage.done,
      ),
    );
    await _invokeNative(
      'complete',
      message: message,
      progress: 1.0,
      stage: ScanActivityStage.done,
      title: current.title,
      designId: current.designId,
      designName: current.designName,
      progressReliable: true,
    );
    await _invokeNative(
      'notify',
      message: message,
      progress: 1.0,
      stage: ScanActivityStage.done,
      title: 'Your room design is ready',
      designId: current.designId,
      designName: current.designName,
      progressReliable: true,
    );
  }

  /// Ends a completed Live Activity once the user has actually opened the
  /// finished design — by tapping the activity/notification, or by reaching
  /// it organically elsewhere in the app. If [designId] is given, this only
  /// takes effect when it matches the currently tracked completed design, so
  /// opening an unrelated past design never dismisses an in-progress activity.
  static Future<void> dismissCompleted({String? designId}) async {
    final current = notifier.value;
    if (current.stage != ScanActivityStage.done) return;
    if (designId != null &&
        current.designId != null &&
        current.designId != designId) {
      return;
    }
    _setNotifierValueSafely(const ScanActivityState.idle());
    _nativeActivityStarted = false;
    await _invokeNative(
      'dismiss',
      message: '',
      progress: 1.0,
      stage: ScanActivityStage.done,
      title: current.title,
    );
  }

  static Future<void> fail({
    String message = 'Your original room is saved. Try again.',
  }) async {
    final current = notifier.value;
    _setNotifierValueSafely(
      current.copyWith(
        isActive: false,
        message: message,
        stage: ScanActivityStage.failed,
      ),
    );
    await _invokeNative(
      'end',
      message: message,
      progress: current.progress.clamp(0.0, 1.0),
      stage: ScanActivityStage.failed,
      title: current.title,
      designId: current.designId,
      designName: current.designName,
      progressReliable: current.progressReliable,
    );
    _nativeActivityStarted = false;
    await _invokeNative(
      'notify',
      message: message,
      progress: current.progress.clamp(0.0, 1.0),
      stage: ScanActivityStage.failed,
      title: 'Your room design needs another try',
      designId: current.designId,
      designName: current.designName,
      progressReliable: current.progressReliable,
    );
  }

  static Future<void> notifyUpdate({
    required String title,
    required String message,
    ScanActivityStage stage = ScanActivityStage.done,
    double progress = 1.0,
    String? designId,
    String? designName,
    bool progressReliable = true,
  }) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    await _invokeNative(
      'notify',
      message: message,
      progress: progress.clamp(0.0, 1.0),
      stage: stage,
      title: title,
      designId: designId,
      designName: designName,
      progressReliable: progressReliable,
    );
  }

  static double? progressFromMessage(String message) {
    final match = RegExp(r'(\d{1,3})%').firstMatch(message);
    if (match == null) return null;
    final pct = int.tryParse(match.group(1) ?? '');
    if (pct == null) return null;
    return (pct / 100).clamp(0.0, 1.0);
  }

  static Future<void> _invokeNative(
    String method, {
    required String message,
    required double progress,
    required ScanActivityStage stage,
    required String title,
    String? designId,
    String? designName,
    bool progressReliable = false,
  }) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, {
        'title': title,
        'message': message,
        'progress': progress,
        'stage': stage.name,
        if ((designId ?? '').trim().isNotEmpty) 'designId': designId!.trim(),
        if ((designName ?? '').trim().isNotEmpty)
          'designName': designName!.trim(),
        'progressReliable': progressReliable,
      });
    } catch (error) {
      debugPrint(
        '[ScanActivityService] Native live activity call failed: $error',
      );
    }
  }
}
