import 'dart:async';
import 'dart:math';

import '../platform/platform_api.dart';

/// Batches discovery engagement events to `POST /events/batch`.
class DiscoveryEventTracker {
  DiscoveryEventTracker._();

  static final instance = DiscoveryEventTracker._();

  static const _flushDelay = Duration(seconds: 2);
  static const _maxBatch = 40;

  final _api = PlatformApi();
  final _queue = <Map<String, String>>[];
  final _impressed = <String>{};
  final _sessionId =
      's_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 20)}';
  Timer? _flushTimer;
  bool _flushing = false;

  String get sessionId => _sessionId;

  void trackImpression(String businessId, {String surface = 'list'}) {
    if (businessId.isEmpty || !_impressed.add(businessId)) return;
    _enqueue(businessId, 'impression', surface);
  }

  void trackClick(String businessId, {String surface = 'list'}) {
    if (businessId.isEmpty) return;
    _enqueue(businessId, 'click', surface);
  }

  void trackConvert(
    String businessId,
    String eventType, {
    String surface = 'detail',
  }) {
    if (businessId.isEmpty) return;
    _enqueue(businessId, eventType, surface);
  }

  void _enqueue(String businessId, String eventType, String surface) {
    _queue.add({
      'businessId': businessId,
      'eventType': eventType,
      'surface': surface,
      'sessionId': _sessionId,
    });
    if (_queue.length >= _maxBatch) {
      unawaited(flush());
      return;
    }
    _flushTimer?.cancel();
    _flushTimer = Timer(_flushDelay, () {
      unawaited(flush());
    });
  }

  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_flushing || _queue.isEmpty) return;
    _flushing = true;
    final batch = List<Map<String, String>>.from(
      _queue.take(_maxBatch),
    );
    _queue.removeRange(0, batch.length);
    try {
      await _api.postPublic('/events/batch', body: {'events': batch});
    } catch (_) {
      // Offline / preview — drop quietly; ranking still works without events.
    } finally {
      _flushing = false;
      if (_queue.isNotEmpty) {
        _flushTimer = Timer(_flushDelay, () {
          unawaited(flush());
        });
      }
    }
  }
}
