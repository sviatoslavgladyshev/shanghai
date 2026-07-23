import 'package:flutter/widgets.dart';

import 'app_theme.dart';
import 'colors.dart';
import 'dimens.dart';

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card(AppThemeData theme, {bool pressed = false}) {
    return [
      BoxShadow(
        color: pressed
            ? theme.shadow.withValues(alpha: theme.isDark ? 0.42 : 0.14)
            : theme.shadowSoft,
        blurRadius: pressed ? 12 : 6,
        offset: Offset(0, pressed ? 4 : 2),
      ),
    ];
  }

  static List<BoxShadow> surface(AppThemeData theme) {
    return [
      BoxShadow(
        color: theme.shadowSoft,
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ];
  }
}

class AppDecorations {
  AppDecorations._();

  static BoxDecoration card({
    required AppThemeData theme,
    Color? color,
    double radius = AppDimens.cardRadius,
    Color? borderColor,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: color ?? theme.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? theme.border, width: 1),
      boxShadow: shadows ?? AppShadows.card(theme),
    );
  }

  static BoxDecoration surface({
    required AppThemeData theme,
    Color? color,
    double radius = AppDimens.radiusL,
    Color? borderColor,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: color ?? theme.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? theme.border, width: 1),
      boxShadow: shadows ?? AppShadows.surface(theme),
    );
  }

  static BoxDecoration pill({
    required AppThemeData theme,
    Color? color,
    Color? borderColor,
  }) {
    return BoxDecoration(
      color: color ?? theme.muted,
      borderRadius: BorderRadius.circular(AppDimens.radiusFull),
      border: Border.all(color: borderColor ?? theme.border, width: 1),
    );
  }

  static BoxDecoration sheet({
    required AppThemeData theme,
    Color? color,
    double radius = AppDimens.radiusL,
  }) {
    return BoxDecoration(
      color: color ?? theme.card,
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
      boxShadow: const [
        BoxShadow(
          color: AppColors.overlay,
          blurRadius: 24,
          offset: Offset(0, -4),
        ),
      ],
    );
  }
}
