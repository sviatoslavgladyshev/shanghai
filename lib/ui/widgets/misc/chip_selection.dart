import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

/// A selectable card/chip backed by [FButton].
///
/// Uses [FButtonVariant.primary] when selected and [FButtonVariant.outline]
/// when not, matching the original dark-filled / bordered design.
class SelectionChip extends StatelessWidget {
  final String label;
  final String? subtitle;
  final Widget? icon;
  final bool isSelected;
  final VoidCallback onTap;
  final bool horizontal;
  final bool liquidGlass;
  final bool sharedGlassLayer;

  const SelectionChip({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    required this.isSelected,
    required this.onTap,
    this.horizontal = false,
    this.liquidGlass = false,
    this.sharedGlassLayer = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    if (liquidGlass) {
      return _LiquidSelectionControl(
        isSelected: isSelected,
        onTap: onTap,
        sharedGlassLayer: sharedGlassLayer,
        child: horizontal
            ? _buildHorizontal(context, theme)
            : _buildVertical(context, theme),
      );
    }

    return FButton(
      onPress: onTap,
      variant: isSelected ? FButtonVariant.primary : FButtonVariant.outline,
      size: FButtonSizeVariant.lg,
      child: horizontal
          ? _buildHorizontal(context, theme)
          : _buildVertical(context, theme),
    );
  }

  Widget _buildHorizontal(BuildContext context, AppThemeData theme) {
    return Builder(
      builder: (ctx) {
        final fg = isSelected
            ? (IconTheme.of(ctx).color ?? const Color(0xFFFFFFFF))
            : theme.textPrimary;
        return Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 12)],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              HugeIcon(
                icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                size: 18,
                color: fg,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildVertical(BuildContext context, AppThemeData theme) {
    return Builder(
      builder: (ctx) {
        final fg = isSelected
            ? (IconTheme.of(ctx).color ?? const Color(0xFFFFFFFF))
            : theme.textPrimary;
        final fgSub = isSelected
            ? fg.withValues(alpha: 0.76)
            : theme.textSecondary;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(height: 8)],
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fg,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.1,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fgSub,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _LiquidSelectionControl extends StatefulWidget {
  final bool isSelected;
  final VoidCallback onTap;
  final Widget child;
  final bool sharedGlassLayer;

  const _LiquidSelectionControl({
    required this.isSelected,
    required this.onTap,
    required this.child,
    required this.sharedGlassLayer,
  });

  @override
  State<_LiquidSelectionControl> createState() =>
      _LiquidSelectionControlState();
}

class _LiquidSelectionControlState extends State<_LiquidSelectionControl> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 24.0;
    final cardContent = ColoredBox(
      color: widget.isSelected ? theme.primary : const Color(0x00000000),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Center(
          child: IconTheme(
            data: IconThemeData(
              color: widget.isSelected ? theme.background : theme.textPrimary,
            ),
            child: widget.child,
          ),
        ),
      ),
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: Container(
          constraints: const BoxConstraints(minHeight: 108),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: _pressed
                      ? (theme.isDark ? 0.16 : 0.05)
                      : (theme.isDark ? 0.28 : 0.16),
                ),
                blurRadius: _pressed ? 9 : 24,
                offset: Offset(0, _pressed ? 3 : 8),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: widget.isSelected
                  ? theme.primary.withValues(alpha: 0.9)
                  : theme.isDark
                  ? const Color(0x42FFFFFF)
                  : theme.glassBorder,
              width: widget.isSelected ? 1.4 : 0.9,
            ),
          ),
          child: IntrinsicHeight(
            child: widget.sharedGlassLayer
                ? LiquidGlass(
                    shape: const LiquidRoundedSuperellipse(
                      borderRadius: radius,
                    ),
                    child: cardContent,
                  )
                : LiquidGlass.withOwnLayer(
                    settings: LiquidGlassSettings(
                      thickness: 22,
                      blur: 18,
                      glassColor: widget.isSelected
                          ? theme.primary.withValues(alpha: 0.28)
                          : theme.isDark
                          ? const Color(0x24000000)
                          : theme.glassCard,
                      lightIntensity: theme.glassLightIntensity,
                      ambientStrength: theme.glassAmbientStrength,
                      saturation: theme.isDark ? 1.1 : 1.18,
                    ),
                    shape: const LiquidRoundedSuperellipse(
                      borderRadius: radius,
                    ),
                    child: cardContent,
                  ),
          ),
        ),
      ),
    );
  }
}
