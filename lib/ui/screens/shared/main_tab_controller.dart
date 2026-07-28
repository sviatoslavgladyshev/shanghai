import 'package:flutter/foundation.dart';

/// Shell-tab requests for [MainHost] without importing discovery screens.
class MainTabController {
  MainTabController._();

  static const int home = 0;
  static const int places = 1;
  static const int trips = 2;
  static const int profile = 3;

  static int? _pendingTab;
  static final List<VoidCallback> _listeners = <VoidCallback>[];

  static void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  static void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  static void selectTab(int index) {
    if (index < 0 || index > 3) return;
    _pendingTab = index;
    for (final listener in List<VoidCallback>.from(_listeners)) {
      listener();
    }
  }

  static int? takePendingTab() {
    final pending = _pendingTab;
    _pendingTab = null;
    return pending;
  }

  static void reset() {
    _pendingTab = null;
  }
}
