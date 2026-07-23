import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';

class SectionCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? leading;
  final Widget? trailing;
  final Widget? eyebrowIcon;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double spacing;
  final Color? backgroundColor;
  final Color? borderColor;
  final Gradient? backgroundGradient;
  final List<BoxShadow>? boxShadow;
  final Clip clipBehavior;
  final TextStyle? eyebrowStyle;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final bool liquidGlass;
  final CrossAxisAlignment crossAxisAlignment;

  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.eyebrow,
    this.leading,
    this.trailing,
    this.eyebrowIcon,
    this.padding,
    this.margin,
    this.borderRadius = 24,
    this.spacing = 12,
    this.backgroundColor,
    this.borderColor,
    this.backgroundGradient,
    this.boxShadow,
    this.clipBehavior = Clip.antiAlias,
    this.eyebrowStyle,
    this.titleStyle,
    this.subtitleStyle,
    this.liquidGlass = false,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  bool get _hasHeader =>
      eyebrow != null ||
      eyebrowIcon != null ||
      title != null ||
      subtitle != null ||
      leading != null ||
      trailing != null;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedTitleStyle =
        titleStyle ??
        theme.text.sectionTitle.copyWith(fontWeight: FontWeight.w700);
    final resolvedSubtitleStyle =
        subtitleStyle ??
        theme.text.caption.copyWith(color: theme.textSecondary);
    final resolvedEyebrowStyle =
        eyebrowStyle ??
        theme.text.overline.copyWith(color: theme.accent, letterSpacing: 0.8);

    Widget? header;
    if (_hasHeader) {
      header = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null || eyebrowIcon != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (eyebrowIcon != null) ...[
                        eyebrowIcon!,
                        const SizedBox(width: 6),
                      ],
                      if (eyebrow != null)
                        Flexible(
                          child: Text(eyebrow!, style: resolvedEyebrowStyle),
                        ),
                    ],
                  ),
                if (eyebrow != null || eyebrowIcon != null)
                  SizedBox(height: spacing * 0.5),
                if (title != null)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (leading != null) ...[
                        leading!,
                        SizedBox(width: spacing * 1.1),
                      ],
                      Expanded(child: Text(title!, style: resolvedTitleStyle)),
                    ],
                  )
                else
                  ?leading,
                if (subtitle != null) ...[
                  SizedBox(height: spacing * 0.35),
                  Text(subtitle!, style: resolvedSubtitleStyle),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[SizedBox(width: spacing), trailing!],
        ],
      );
    }

    final innerContent = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        if (header != null) ...[header, SizedBox(height: spacing)],
        child,
      ],
    );

    if (liquidGlass) {
      final glassFill = backgroundColor ?? theme.glassCard;

      return Container(
        margin: margin,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow:
              boxShadow ??
              [
                BoxShadow(
                  color: theme.glassShadow(),
                  blurRadius: theme.isDark ? 22 : 28,
                  offset: const Offset(0, 10),
                ),
              ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: borderColor ?? theme.glassBorder,
            width: 0.9,
          ),
        ),
        child: LiquidGlass.withOwnLayer(
          settings: LiquidGlassSettings(
            thickness: theme.isDark ? 24 : 18,
            blur: theme.isDark ? 20 : 18,
            glassColor: glassFill,
            lightIntensity: theme.glassLightIntensity,
            ambientStrength: theme.glassAmbientStrength,
            saturation: theme.isDark ? 1.1 : 1.18,
          ),
          shape: LiquidRoundedSuperellipse(borderRadius: borderRadius),
          clipBehavior: Clip.none,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: Padding(
              padding: padding ?? const EdgeInsets.all(16),
              child: innerContent,
            ),
          ),
        ),
      );
    }

    final decoration = BoxDecoration(
      color: backgroundColor,
      gradient:
          backgroundGradient ??
          (backgroundColor == null
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(
                          theme.card,
                          theme.surfaceAlt,
                          theme.isDark ? 0.32 : 0.18,
                        ) ??
                        theme.card,
                    theme.card,
                  ],
                )
              : null),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: borderColor ?? theme.border.withValues(alpha: 0.92),
        width: 1,
      ),
      boxShadow:
          boxShadow ??
          [
            BoxShadow(
              color: theme.shadowSoft,
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
    );

    return Container(
      margin: margin,
      child: FCard.raw(
        clipBehavior: clipBehavior,
        style: FCardStyleDelta.delta(
          decoration: DecorationDelta.value(decoration),
        ),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: innerContent,
        ),
      ),
    );
  }
}
