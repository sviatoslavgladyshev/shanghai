import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

class BottomActionBar extends StatelessWidget {
  final String? price;
  final String buttonText;
  final List<List<dynamic>>? buttonIcon;
  final VoidCallback onPressed;
  final Color buttonColor;

  const BottomActionBar({
    super.key,
    this.price,
    this.buttonIcon,
    required this.buttonText,
    required this.onPressed,
    this.buttonColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.card,
        border: Border(top: BorderSide(color: theme.border, width: 1)),
      ),
      child: Row(
        children: [
          if (price != null) ...[
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: theme.glassShadow(),
                    blurRadius: theme.isDark ? 14 : 18,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.glassBorder, width: 0.9),
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: theme.isDark ? 18 : 14,
                  blur: theme.isDark ? 14 : 12,
                  glassColor: theme.glassCard,
                  lightIntensity: theme.glassLightIntensity,
                  ambientStrength: theme.glassAmbientStrength,
                  saturation: theme.isDark ? 1.05 : 1.12,
                ),
                shape: const LiquidRoundedSuperellipse(borderRadius: 16),
                clipBehavior: Clip.none,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Text(
                    price!,
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: FButton(
              onPress: onPressed,
              variant: FButtonVariant.primary,
              mainAxisSize: MainAxisSize.max,
              prefixBuilder: buttonIcon == null
                  ? null
                  : (ctx, style, textStyle, iconStyle, progressStyle, _) {
                      final fg = iconStyle.color ?? const Color(0xFFFFFFFF);
                      return HugeIcon(icon: buttonIcon!, size: 16, color: fg);
                    },
              builder: (ctx, style, textStyle, iconStyle, progressStyle, _) {
                // FButtonContent already wraps this in its own Flexible, so
                // returning another one here causes a duplicate
                // ParentDataWidget conflict on the underlying RichText.
                return Text(
                  buttonText,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
