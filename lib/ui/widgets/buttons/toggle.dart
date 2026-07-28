import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';

enum AppThemeMode { system, light, dark }

class ThemeModeToggle extends StatelessWidget {
  final AppThemeMode value;
  final ValueChanged<AppThemeMode> onChanged;
  final bool showIcons;

  const ThemeModeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.showIcons = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.of(context).size.width;

    final outerPadding = (width * 0.012).clamp(3.0, 5.0).toDouble();
    final verticalPadding = (width * 0.028).clamp(8.0, 11.0).toDouble();
    final fontSize = (width * 0.032).clamp(11.5, 13.5).toDouble();
    // Extra breathing room added on top of the text/icon-driven minimum so
    // the bar reads taller without touching icon/text size.
    const extraHeight = 14.0;
    final controlHeight =
        fontSize + (verticalPadding * 2) + (outerPadding * 2) + extraHeight;

    // Visible order: Light (0), Dark (1), Auto/System (2)
    final segments = [
      GlassSegment(
        label: 'Светлая',
        icon: showIcons
            ? const _ThemedHugeIcon(icon: HugeIcons.strokeRoundedSun01)
            : null,
      ),
      GlassSegment(
        label: 'Тёмная',
        icon: showIcons
            ? const _ThemedHugeIcon(icon: HugeIcons.strokeRoundedMoon02)
            : null,
      ),
      GlassSegment(
        label: 'Авто',
        icon: showIcons
            ? const _ThemedHugeIcon(icon: HugeIcons.strokeRoundedComputer)
            : null,
      ),
    ];

    final glassColor = theme.isDark
        ? const Color(0x2EFFFFFF)
        : const Color(0xFFE4E9EF);
    final highlightColor = theme.isDark
        ? const Color(0x38FFFFFF)
        : const Color(0xFFFFFFFF);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.32 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          if (!theme.isDark)
            BoxShadow(
              color: theme.shadow.withValues(alpha: 0.08),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.isDark ? const Color(0x3DFFFFFF) : theme.glassBorder,
          width: 0.8,
        ),
      ),
      child: GlassSegmentedControl(
        segments: segments,
        selectedIndex: _selectedIndex(value),
        onSegmentSelected: (index) => onChanged(_modeForIndex(index)),
        height: controlHeight,
        borderRadius: 999,
        padding: EdgeInsets.all(outerPadding),
        backgroundColor: glassColor,
        indicatorColor: highlightColor,
        useOwnLayer: true,
        settings: theme.cleanGlassSettings(
          thickness: 20,
          blur: 16,
          glassColor: glassColor,
        ),
        indicatorSettings: theme.isDark
            ? theme.cleanGlassSettings(
                thickness: 16,
                blur: 14,
                glassColor: highlightColor,
              )
            : theme.cleanGlassSettings(
                thickness: 6,
                blur: 4,
                glassColor: highlightColor,
              ),
        indicatorExpansion: const EdgeInsets.symmetric(
          horizontal: 6,
          vertical: 4,
        ),
        glowColor: theme.glassHighlight.withValues(
          alpha: theme.isDark ? 0.12 : 0.32,
        ),
        selectedTextStyle: TextStyle(
          color: theme.textPrimary,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
        unselectedTextStyle: TextStyle(
          color: theme.textSecondary,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // Light = 0, Dark = 1, Auto/System = 2
  static int _selectedIndex(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return 0;
      case AppThemeMode.dark:
        return 1;
      case AppThemeMode.system:
        return 2;
    }
  }

  static AppThemeMode _modeForIndex(int index) {
    switch (index) {
      case 0:
        return AppThemeMode.light;
      case 1:
        return AppThemeMode.dark;
      default:
        return AppThemeMode.system;
    }
  }
}

class _ThemedHugeIcon extends StatelessWidget {
  final List<List<dynamic>> icon;

  const _ThemedHugeIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    return HugeIcon(
      icon: icon,
      size: iconTheme.size ?? 16,
      color: iconTheme.color ?? const Color(0xFF000000),
    );
  }
}
