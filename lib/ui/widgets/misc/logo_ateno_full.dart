import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../core/theme/theme.dart';
import 'logo_ateno.dart';
import '../../../core/theme/typography.dart';

class AtenoInAppLogo extends StatelessWidget {
  final double size;
  final Color contentColor;
  final Color pillColor;
  final Color borderColor;
  final bool showLogo;
  final bool showText;
  final bool usePill;
  final double blurSigma;

  const AtenoInAppLogo({
    super.key,
    this.size = 28,
    this.contentColor = const Color(0xFFFFFFFF),
    this.pillColor = const Color(0x33FFFFFF),
    this.borderColor = const Color(0x33FFFFFF),
    this.showLogo = true,
    this.showText = true,
    this.usePill = true,
    this.blurSigma = 12.0,
  });

  @override
  Widget build(BuildContext context) {
    // 1. Build the internal content (Logo and/or Text)
    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLogo)
          Padding(
            padding: EdgeInsets.only(top: size * 0.12),
            child: AtenoLogo(size: size, color: contentColor),
          ),
        if (showLogo && showText) const SizedBox(width: 5),
        if (showText)
          Text(
            'Ateno',
            style: AppTextStyles.screenTitle.copyWith(
              fontSize: size * 0.8, // Scales text relative to logo size
              fontWeight: FontWeight.w700,
              color: contentColor,
              letterSpacing: 0.5,
              shadows: [
                Shadow(
                  offset: const Offset(0, 1),
                  blurRadius: 4,
                  color: const Color(0x40000000),
                ),
              ],
            ),
          ),
      ],
    );

    // 2. Return plain content if "pill" is disabled
    if (!usePill) return content;

    // 3. Return the liquid glass pill wrapper
    final radius = size * 1.2;
    return GlassContainer(
      useOwnLayer: true,
      shape: LiquidRoundedSuperellipse(borderRadius: radius),
      settings: LiquidGlassSettings(
        thickness: blurSigma * 1.5,
        blur: blurSigma,
        glassColor: pillColor,
        lightIntensity: 1.1,
        ambientStrength: 0.15,
        saturation: 1.05,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: content,
        ),
      ),
    );
  }
}
