import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';

/// Horizontal glass-pill progress bar fill — the same chrome used for
/// generation progress on the design tracking screen, for places (like the
/// home screen's live activity card) that want that fill-bar treatment
/// instead of a step-by-step node timeline.
class GlassLinearProgressBar extends StatelessWidget {
  /// Progress fraction (0.0–1.0). Pass null for an indeterminate sweep when
  /// no real progress signal is available.
  final double? value;
  final bool compact;

  const GlassLinearProgressBar({
    super.key,
    required this.value,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fillColor = theme.isDark ? AppColors.white : AppColors.black;
    final trackColor = theme.isDark
        ? const Color(0x24FFFFFF)
        : const Color(0x14000000);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.2 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: GlassContainer(
        useOwnLayer: true,
        height: compact ? 30 : 32,
        padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 10),
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        settings: LiquidGlassSettings(
          thickness: 18,
          blur: 16,
          glassColor: theme.isDark
              ? const Color(0x22000000)
              : const Color(0x70FFFFFF),
          lightIntensity: theme.isDark ? 1.0 : 1.45,
          ambientStrength: theme.isDark ? 0.48 : theme.glassAmbientStrength,
          saturation: 1.0,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final target = value;
            return Center(
              child: SizedBox(
                width: constraints.maxWidth,
                height: compact ? 7 : 8,
                child: target == null
                    // No real progress signal — sweep indeterminately.
                    ? GlassProgressIndicator.linear(
                        height: compact ? 7 : 8,
                        minWidth: 1,
                        color: fillColor,
                        backgroundColor: trackColor,
                      )
                    // begin:0 only applies to the first frame —
                    // TweenAnimationBuilder re-tweens from whatever value is
                    // currently on screen whenever `value` changes, so
                    // progress updates animate smoothly.
                    : TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: target.clamp(0.0, 1.0),
                        ),
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        builder: (context, animatedValue, _) {
                          return GlassProgressIndicator.linear(
                            value: animatedValue,
                            height: compact ? 7 : 8,
                            minWidth: 1,
                            color: fillColor,
                            backgroundColor: trackColor,
                          );
                        },
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
