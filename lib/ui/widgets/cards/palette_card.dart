import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

const _kCardRadius = AppDimens.imageRadius;

class PaletteCard extends StatelessWidget {
  final String label;
  final List<Color> colors;
  final bool isSelected;
  final VoidCallback? onTap;

  const PaletteCard({
    super.key,
    required this.label,
    required this.colors,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap?.call();
      },
      child: AnimatedScale(
        scale: isSelected ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kCardRadius),
            border: Border.all(
              color: isSelected ? theme.primary : theme.border,
              width: isSelected ? 2.0 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: theme.primary.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              _kCardRadius - (isSelected ? 2.0 : 1.0),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Top Color Blocks
                Positioned.fill(
                  bottom: 34, // Space for the label bar
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: colors
                        .map(
                          (color) => Expanded(child: Container(color: color)),
                        )
                        .toList(),
                  ),
                ),
                Positioned.fill(
                  bottom: 34, // Don't overlay the label bar
                  child: LiquidGlass.withOwnLayer(
                    settings: LiquidGlassSettings(
                      thickness: isSelected ? 14 : 6,
                      blur: 0,
                      glassColor: isSelected
                          ? theme.primary.withValues(alpha: 0.24)
                          : const Color(0x1F000000),
                      lightIntensity: theme.isDark ? 1.04 : 1.2,
                      ambientStrength: theme.isDark ? 0.36 : 0.24,
                      saturation: 1.05,
                    ),
                    shape: const LiquidRoundedSuperellipse(borderRadius: 0),
                    child: const SizedBox.expand(),
                  ),
                ),
                // Bottom Label Bar
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 34,
                    color: isSelected ? theme.primary : theme.card,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected
                                  ? theme.background
                                  : theme.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (isSelected)
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                            color: theme.background,
                            size: 14,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
