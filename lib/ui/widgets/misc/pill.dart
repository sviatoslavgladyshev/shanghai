import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';

class AppPill extends StatelessWidget {
  final String? label;
  final List<List<dynamic>>? icon;

  final double? horizontalPadding;
  final double? verticalPadding;
  final double? iconSize;
  final double? spacing;

  final Color? backgroundColor;
  final Color? borderColor;
  final Color? textColor;
  final Color? iconColor;

  final BorderRadius? borderRadius;
  final TextStyle? textStyle;
  final double? borderWidth;

  final VoidCallback? onTap;

  const AppPill({
    super.key,
    this.label,
    this.icon,
    this.horizontalPadding,
    this.verticalPadding,
    this.iconSize,
    this.spacing,
    this.backgroundColor,
    this.borderColor,
    this.textColor,
    this.iconColor,
    this.borderRadius,
    this.textStyle,
    this.borderWidth,
    this.onTap,
  }) : assert(
         label != null || icon != null,
         'AppPill must have at least a label or an icon.',
       );

  bool get _hasLabel => label != null && label!.trim().isNotEmpty;
  bool get _hasIcon => icon != null;

  @override
  Widget build(BuildContext context) {
    final double hPadding = horizontalPadding ?? 12;
    final double vPadding = verticalPadding ?? 6;
    final double iconSz = iconSize ?? 16;
    final double gap = spacing ?? 6;

    final Color txt = textColor ?? context.appTheme.textPrimary;
    final Color icn = iconColor ?? context.appTheme.textSecondary;

    final pillRadius = borderRadius ?? BorderRadius.circular(999);
    final pillTextStyle = (textStyle ?? AppTextStyles.label).copyWith(color: txt);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_hasIcon) HugeIcon(icon: icon!, size: iconSz, color: icn),
        if (_hasIcon && _hasLabel) SizedBox(width: gap),
        if (_hasLabel) Text(label!, style: pillTextStyle),
      ],
    );

    final theme = context.appTheme;
    final radius = pillRadius.topLeft.x;

    final pill = Container(
      decoration: BoxDecoration(
        borderRadius: pillRadius,
        boxShadow: [
          BoxShadow(
            color: theme.glassShadow(),
            blurRadius: theme.isDark ? 12 : 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: pillRadius,
        border: Border.all(
          color: borderColor ?? theme.glassBorder,
          width: borderWidth ?? 0.9,
        ),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: theme.isDark ? 16 : 12,
          blur: theme.isDark ? 12 : 10,
          glassColor: backgroundColor ?? theme.glassCard,
          lightIntensity: theme.glassLightIntensity,
          ambientStrength: theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.05 : 1.12,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        clipBehavior: Clip.none,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: vPadding),
          child: content,
        ),
      ),
    );

    if (onTap == null) return pill;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: pill,
    );
  }
}
