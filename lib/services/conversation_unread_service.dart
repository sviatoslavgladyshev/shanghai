import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/auth/cognito_auth_service.dart';
import '../data/platform/platform_api.dart';
import '../data/platform/platform_models.dart';

/// App-wide unread conversation count for the Trips tab badge.
///
/// Source of truth: sum of `unread_count` from `GET /conversations`
/// (backend counts messages after `customer_last_read_at`).
class ConversationUnreadService {
  ConversationUnreadService._();
  static final instance = ConversationUnreadService._();

  final ValueNotifier<int> totalUnread = ValueNotifier<int>(0);
  final _api = PlatformApi();
  Timer? _poller;
  bool _refreshing = false;

  void start() {
    _poller?.cancel();
    _poller = Timer.periodic(const Duration(seconds: 8), (_) {
      unawaited(refresh());
    });
    unawaited(refresh());
  }

  void stop() {
    _poller?.cancel();
    _poller = null;
  }

  /// Apply a known list (avoids an extra network hop after list load).
  void applyConversations(Iterable<ConversationSummary> items) {
    final total = items.fold<int>(0, (sum, c) => sum + c.unreadCount);
    if (totalUnread.value != total) {
      totalUnread.value = total;
    }
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    final auth = CognitoAuthService.instance;
    if (auth.isGuestSession ||
        auth.authState.value != StartupAuthState.authenticated) {
      if (totalUnread.value != 0) totalUnread.value = 0;
      return;
    }
    _refreshing = true;
    try {
      final raw = await _api.get('/conversations');
      if (raw is! List) return;
      final items = raw
          .whereType<Map>()
          .map(
            (e) => ConversationSummary.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      applyConversations(items);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('ConversationUnreadService.refresh failed: $error');
      }
    } finally {
      _refreshing = false;
    }
  }
}
