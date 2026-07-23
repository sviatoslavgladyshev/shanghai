import 'package:flutter/widgets.dart';

/// Visual tokens for the "Creating your design" tracking screen, kept here
/// so the hero photo, glass cards, and the Scan → Design → Results tracker
/// can be tuned without hunting through the widget tree. Other colors come
/// from the app's existing black-and-white dark theme via
/// `context.appTheme` — this screen doesn't override that palette.
class DesignTrackingTheme {
  DesignTrackingTheme._();

  static const double heroRadius = 32;
  static const double glassCardRadius = 22;

  /// The single accent color used for the tracker's active step and its
  /// connecting line. Completed/pending steps stay neutral so this is the
  /// only color doing work in the tracker.
  static const Color trackerAccent = Color(0xFF8EA2FF);

  /// Color of the soft glow behind the tracker panel and the active node.
  /// Kept equal to [trackerAccent] by default — same hue, different alpha —
  /// so the glow reads as "this accent, lit up" rather than a second color.
  static const Color trackerGlow = Color(0xFF8EA2FF);
}
