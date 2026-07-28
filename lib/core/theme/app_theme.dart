import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

class AppThemeData {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color card;
  final Color muted;
  final Color border;
  final Color borderLight;
  final Color primary;
  final Color primaryLight;
  final Color accent;
  final Color accentAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color shadow;
  final Color shadowSoft;
  final Color destructive;
  final Color destructiveMuted;
  final Color success;
  final Color successMuted;

  const AppThemeData({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.card,
    required this.muted,
    required this.border,
    required this.borderLight,
    required this.primary,
    required this.primaryLight,
    required this.accent,
    required this.accentAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.shadow,
    required this.shadowSoft,
    required this.destructive,
    required this.destructiveMuted,
    required this.success,
    required this.successMuted,
  });

  bool get isDark => brightness == Brightness.dark;

  static const light = AppThemeData(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF8FAFC),
    surfaceAlt: Color(0xFFF2F4F8),
    card: Color(0xFFFFFFFF),
    muted: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    borderLight: Color(0xFFF1F5F9),
    primary: Color(0xFF000000),
    primaryLight: Color(0xFF1C1C1E),
    accent: Color(0xFF000000),
    accentAlt: Color(0xFF1C1C1E),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF64748B),
    textMuted: Color(0xFF94A3B8),
    shadow: Color(0x14000000),
    shadowSoft: Color(0x0A000000),
    destructive: Color(0xFFEF4444),
    destructiveMuted: Color(0xFFFEF2F2),
    success: Color(0xFF16A34A),
    successMuted: Color(0xFFF0FDF4),
  );

  static const dark = AppThemeData(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    surface: Color(0xFF0A0A0A),
    surfaceAlt: Color(0xFF121212),
    card: Color(0xFF121212),
    muted: Color(0xFF1A1A1A),
    border: Color(0xFF2A2A2A),
    borderLight: Color(0xFF1F1F1F),
    primary: Color(0xFFF5F5F5),
    primaryLight: Color(0xFFE5E5E5),
    accent: Color(0xFFF5F5F5),
    accentAlt: Color(0xFFE5E5E5),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFD4D4D4),
    textMuted: Color(0xFFA3A3A3),
    shadow: Color(0x44000000),
    shadowSoft: Color(0x22000000),
    destructive: Color(0xFFF87171),
    destructiveMuted: Color(0xFF3A1216),
    success: Color(0xFF34D399),
    successMuted: Color(0xFF0F2A1B),
  );

  static AppThemeData fromBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

class AppThemeScope extends InheritedWidget {
  final AppThemeData data;

  const AppThemeScope({super.key, required this.data, required super.child});

  static AppThemeData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    return scope?.data ?? AppThemeData.light;
  }

  @override
  bool updateShouldNotify(AppThemeScope oldWidget) => oldWidget.data != data;
}

extension AppThemeContext on BuildContext {
  AppThemeData get appTheme => AppThemeScope.of(this);
}

extension AppThemeGlass on AppThemeData {
  Color get glassControl =>
      isDark ? const Color(0x3D000000) : const Color(0xD6FFFFFF);

  Color get glassControlPressed =>
      isDark ? const Color(0x4A000000) : const Color(0xE8FFFFFF);

  Color get glassControlOverlay =>
      isDark ? const Color(0x12000000) : const Color(0x2EFFFFFF);

  /// Clean frosted fill for cards/rows. Light mode stays near-white so
  /// refraction never reads as a muddy gray smear on flat backgrounds.
  Color get glassCard =>
      isDark ? const Color(0x24000000) : const Color(0xF2FFFFFF);

  Color get glassCardPressed =>
      isDark ? const Color(0x38FFFFFF) : const Color(0xFFFFFFFF);

  Color get glassBorder =>
      isDark ? const Color(0x42FFFFFF) : const Color(0x66C5CDD6);

  Color get glassControlBorder =>
      isDark ? const Color(0x38FFFFFF) : const Color(0x73C5CDD6);

  Color get glassHighlight =>
      isDark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF);

  /// Track fill for [GlassSegmentedControl] — card/glass, never blue-gray.
  Color get glassSegmentTrack => isDark
      ? const Color(0xFF080A0D).withValues(alpha: 0.42)
      : card.withValues(alpha: 0.72);

  /// Sliding indicator fill for [GlassSegmentedControl].
  Color get glassSegmentIndicator => isDark
      ? const Color(0x57FFFFFF)
      : const Color(0xEBFFFFFF);

  /// Shared selected tint for platform choice chips (buttons, dates, times).
  Color get glassSelectedFill => accent.withValues(alpha: isDark ? 0.28 : 0.16);

  Color glassShadow({bool pressed = false}) {
    final alpha = pressed ? (isDark ? 0.34 : 0.10) : (isDark ? 0.3 : 0.12);
    return shadow.withValues(alpha: alpha);
  }

  double get glassLightIntensity => isDark ? 1.08 : 1.25;

  double get glassAmbientStrength => isDark ? 0.48 : 0.16;

  /// Shared settings for clean liquid-glass surfaces (cards, pills, sheets).
  LiquidGlassSettings cleanGlassSettings({
    double? thickness,
    double? blur,
    Color? glassColor,
  }) {
    return LiquidGlassSettings(
      thickness: thickness ?? (isDark ? 16 : 10),
      blur: blur ?? (isDark ? 16 : 12),
      glassColor:
          glassColor ??
          (isDark ? const Color(0x3D000000) : const Color(0xE8FFFFFF)),
      refractiveIndex: 1.05,
      chromaticAberration: 0,
      lightIntensity: isDark ? glassLightIntensity : 1.15,
      ambientStrength: isDark ? glassAmbientStrength : 0.14,
      saturation: 1.0,
      whitenStrength: isDark ? 0 : 0.55,
      whitenGated: false,
      shadowElevation: 0.6,
    );
  }
}
