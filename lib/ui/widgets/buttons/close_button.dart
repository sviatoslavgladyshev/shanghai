import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../core/theme/theme.dart';

class AppCloseButton extends StatelessWidget {
  final VoidCallback? onTap;
  final double size;

  const AppCloseButton({super.key, this.onTap, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: theme.shadow.withValues(
                alpha: theme.isDark ? 0.26 : 0.055,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: GlassButton.custom(
          width: size,
          height: size,
          label: 'Close',
          useOwnLayer: true,
          shape: const LiquidOval(),
          settings: LiquidGlassSettings(
            thickness: 18,
            blur: 18,
            glassColor: theme.glassControl,
            lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
            ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
            saturation: theme.isDark ? 1.1 : 1.18,
          ),
          interactionScale: 1.04,
          stretch: 0.18,
          glowColor: theme.glassHighlight.withValues(
            alpha: theme.isDark ? 0.12 : 0.35,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.glassControlOverlay,
              border: Border.all(color: theme.glassControlBorder, width: 0.75),
            ),
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedCancel01,
                size: size >= 42 ? 20 : AppDimens.iconSizeM,
                color: theme.textPrimary,
              ),
            ),
          ),
          onTap: () {
            HapticFeedback.lightImpact();
            if (onTap != null) {
              onTap!();
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
      ),
    );
  }
}
