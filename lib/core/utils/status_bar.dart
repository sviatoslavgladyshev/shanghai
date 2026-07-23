import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Centralised status-bar style utility.
///
/// **Imperative** (call from initState / callbacks):
/// ```dart
/// StatusBar.set(Brightness.dark);
/// StatusBar.set(Brightness.light, color: Colors.transparent);
/// ```
///
/// **Declarative** (wrap a subtree — uses AnnotatedRegion):
/// ```dart
/// StatusBar(brightness: Brightness.dark, child: Scaffold(...))
/// ```
class StatusBar extends StatelessWidget {
  final Brightness brightness;
  final Color color;
  final Widget child;

  const StatusBar({
    super.key,
    required this.brightness,
    this.color = const Color(0x00000000),
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _styleFor(brightness, color),
      child: child,
    );
  }

  // ── Imperative helper ───────────────────────────────────────────────────────

  /// Immediately applies a status-bar style.
  ///
  /// [brightness] controls the *background* brightness of the area behind the
  /// status bar.  Icon colours are set automatically:
  ///   - [Brightness.dark]  → light (white) icons
  ///   - [Brightness.light] → dark icons
  static void set({
    Brightness brightness = Brightness.light,
    Color color = const Color(0x00000000),
  }) {
    SystemChrome.setSystemUIOverlayStyle(_styleFor(brightness, color));
  }

  // ── Private ─────────────────────────────────────────────────────────────────

  static SystemUiOverlayStyle _styleFor(Brightness brightness, Color color) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: color,
      statusBarBrightness: brightness,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );
  }
}
