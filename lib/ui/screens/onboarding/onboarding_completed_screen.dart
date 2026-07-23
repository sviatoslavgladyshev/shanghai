// File: lib/components/onboarding_pages/almost_done_onboarding.dart

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/misc/ateno_circle_icon.dart';
import 'onboarding_step_scaffold.dart';

class AlmostDoneOnboarding extends StatelessWidget {
  final VoidCallback onScanTap;

  const AlmostDoneOnboarding({super.key, required this.onScanTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    return OnboardingStepScaffold(
      bodyAlignment: Alignment.center,
      contentPadding: const EdgeInsets.fromLTRB(
        AppDimens.gapXL,
        AppDimens.gapXL,
        AppDimens.gapXL,
        AppDimens.gapXL,
      ),
      footer: LiquidGlassCtaButton(
        text: 'Scan Room',
        icon: HugeIcons.strokeRoundedCamera01,
        // Dark theme: white glass. Light theme: black glass. Both at a
        // full-pill radius, matching the welcome screen's "Start Ateno" CTA.
        light: theme.isDark,
        borderRadius: 26,
        solidFill: true,
        onTap: onScanTap,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AtenoCircleIcon(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedSparkles,
              size: 46,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: AppDimens.gapXL),
          Text(
            'Almost done.',
            textAlign: TextAlign.center,
            style: text.display.copyWith(
              fontSize: 28,
              letterSpacing: -0.6,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppDimens.gapS + 4),
          Text(
            'Generate your 3D redesign.',
            textAlign: TextAlign.center,
            style: text.title.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppDimens.gapM),
          Text(
            'Scan your room with your camera. Ateno will process the spatial data and output a fully redesigned 3D model.',
            textAlign: TextAlign.center,
            style: text.body.copyWith(
              color: theme.textSecondary,
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
