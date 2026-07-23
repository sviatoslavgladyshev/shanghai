import 'dart:async';

import 'package:flutter/widgets.dart';

import 'design_service.dart';

/// Single shared poller for backend design status.
///
/// Every consumer that needs periodic status updates for a design (result
/// screen, 3D recovery service, …) subscribes via [watch] instead of running
/// its own `Timer`. Per design there is exactly one polling loop:
///
/// - starts when the first listener subscribes,
/// - stops automatically when the last listener unsubscribes,
/// - pauses while the app is backgrounded and resumes (with an immediate
///   poll) when it returns to the foreground,
/// - backs off to a slower interval while the network is unavailable.
///
/// Combined with `DesignService.getDesignStatusLookup`'s in-flight
/// deduplication and short reuse window, this guarantees at most one status
/// GET per design per poll tick, no matter how many listeners exist.
class DesignStatusPollHub {
  DesignStatusPollHub._();

  static const Duration pollInterval = Duration(seconds: 5);
  static const Duration offlinePollInterval = Duration(seconds: 20);

  static final Map<String, _DesignStatusPollEntry> _entries = {};
  static _HubLifecycleObserver? _lifecycleObserver;

  /// A broadcast stream of status lookups for [designId]. Subscribing starts
  /// the shared poll loop (with an immediate poll); cancelling the last
  /// subscription stops it.
  static Stream<DesignStatusLookup> watch(String designId) {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty) {
      return const Stream<DesignStatusLookup>.empty();
    }
    final entry = _entries.putIfAbsent(
      trimmedDesignId,
      () => _DesignStatusPollEntry(trimmedDesignId),
    );
    return entry.controller.stream;
  }

  /// Forces an immediate poll for [designId] (no-op when nobody is
  /// watching it). The result is delivered through the [watch] stream.
  static Future<void> pollNow(String designId) async {
    final entry = _entries[designId.trim()];
    if (entry == null) return;
    await entry.poll();
  }

  static bool get _isResumed {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  static void _ensureLifecycleObserver() {
    if (_lifecycleObserver != null) return;
    _lifecycleObserver = _HubLifecycleObserver();
    WidgetsBinding.instance.addObserver(_lifecycleObserver!);
  }

  static void _handleLifecycleChanged(AppLifecycleState state) {
    final entries = _entries.values.toList(growable: false);
    _trace(
      'lifecycle',
      fields: {'state': state.name, 'entries': entries.length},
    );
    if (state == AppLifecycleState.resumed) {
      for (final entry in entries) {
        entry.schedule(immediate: true);
      }
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      for (final entry in entries) {
        entry.pauseTimer();
      }
    }
  }

  static void _removeEntry(String designId) {
    _entries.remove(designId);
  }

  static void _trace(String event, {Map<String, Object?> fields = const {}}) {
    final payload = fields.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint(
      '[NetworkTrace] ${DateTime.now().toIso8601String()} '
      'component=DesignStatusPollHub event=$event $payload',
    );
  }
}

class _DesignStatusPollEntry {
  final String designId;
  late final StreamController<DesignStatusLookup> controller;
  Timer? _timer;
  bool _polling = false;
  bool _offlineBackoff = false;
  bool _disposed = false;

  _DesignStatusPollEntry(this.designId) {
    controller = StreamController<DesignStatusLookup>.broadcast(
      onListen: () {
        DesignStatusPollHub._ensureLifecycleObserver();
        schedule(immediate: true);
      },
      onCancel: () {
        // Broadcast onCancel fires when the *last* listener unsubscribes.
        if (!controller.hasListener) {
          _dispose();
        }
      },
    );
  }

  Future<void> poll() async {
    if (_disposed || _polling) return;
    _polling = true;
    final watch = Stopwatch()..start();
    DesignStatusPollHub._trace(
      'poll.start',
      fields: {'designId': designId, 'lifecycle': _lifecycleName},
    );
    try {
      final lookup = await DesignService.getDesignStatusLookup(designId);
      _offlineBackoff = lookup.isAuthoritativeUnavailable;
      DesignStatusPollHub._trace(
        'poll.done',
        fields: {
          'designId': designId,
          'elapsedMs': watch.elapsedMilliseconds,
          'offlineBackoff': _offlineBackoff,
          'generationState': lookup.snapshot?.backendGenerationState.name,
          'threeDState': lookup.snapshot?.backendThreeDState.name,
          'notFound': lookup.notFound,
          'networkUnavailable': lookup.networkUnavailable,
          'requestFailed': lookup.requestFailed,
        },
      );
      if (!_disposed && controller.hasListener) {
        controller.add(lookup);
      }
    } catch (error) {
      // getDesignStatusLookup only throws for moderation blocks, which are
      // reported globally through ModerationGuardService — keep the poll
      // loop quiet and back off.
      _offlineBackoff = true;
      DesignStatusPollHub._trace(
        'poll.error',
        fields: {
          'designId': designId,
          'elapsedMs': watch.elapsedMilliseconds,
          'error': _describeError(error),
        },
      );
    } finally {
      _polling = false;
      schedule(immediate: false);
    }
  }

  void schedule({required bool immediate}) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    if (!controller.hasListener) return;
    if (!DesignStatusPollHub._isResumed) {
      DesignStatusPollHub._trace(
        'schedule.paused',
        fields: {'designId': designId, 'lifecycle': _lifecycleName},
      );
      return;
    }
    if (immediate) {
      DesignStatusPollHub._trace(
        'schedule.immediate',
        fields: {'designId': designId, 'offlineBackoff': _offlineBackoff},
      );
      unawaited(poll());
      return;
    }
    final delay = _offlineBackoff
        ? DesignStatusPollHub.offlinePollInterval
        : DesignStatusPollHub.pollInterval;
    DesignStatusPollHub._trace(
      'schedule.timer',
      fields: {
        'designId': designId,
        'delayMs': delay.inMilliseconds,
        'offlineBackoff': _offlineBackoff,
      },
    );
    _timer = Timer(delay, () => unawaited(poll()));
  }

  void pauseTimer() {
    _timer?.cancel();
    _timer = null;
    DesignStatusPollHub._trace('timer.pause', fields: {'designId': designId});
  }

  void _dispose() {
    if (_disposed) return;
    _disposed = true;
    pauseTimer();
    DesignStatusPollHub._removeEntry(designId);
    unawaited(controller.close());
  }

  String get _lifecycleName =>
      WidgetsBinding.instance.lifecycleState?.name ?? 'unknown';

  String _describeError(Object error) {
    final type = error.runtimeType.toString();
    final text = error.toString().replaceAll('\n', ' ');
    return text.length > 180
        ? '$type:${text.substring(0, 180)}...'
        : '$type:$text';
  }
}

class _HubLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    DesignStatusPollHub._handleLifecycleChanged(state);
  }
}
