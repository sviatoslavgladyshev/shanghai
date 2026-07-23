// File: lib/components/onboarding_pages/social_proof_onboarding.dart

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/theme.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import 'onboarding_step_scaffold.dart';

class SocialProofOnboarding extends StatelessWidget {
  final bool isProcessing;
  final VoidCallback onContinue;

  const SocialProofOnboarding({
    super.key,
    required this.isProcessing,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;

    return OnboardingStepScaffold(
      contentPadding: const EdgeInsets.fromLTRB(
        AppDimens.gapL,
        AppDimens.gapXL,
        AppDimens.gapL,
        AppDimens.gapXL,
      ),
      footer: LiquidGlassCtaButton(
        text: 'Continue',
        light: theme.isDark,
        borderRadius: 26,
        solidFill: true,
        onTap: onContinue,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'User Experiences',
            style: text.display.copyWith(
              fontSize: 28,
              letterSpacing: -0.6,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppDimens.gapS),
          Text(
            'See what people say about Ateno',
            style: text.body.copyWith(
              fontSize: 16,
              color: theme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppDimens.gapXL),
          _buildReviewCard(
            context,
            'Sarah M.',
            5,
            'The scan-to-design pipeline is exceptionally reliable. It generated a mathematically accurate 3D representation of my physical space within minutes.',
          ),
          const SizedBox(height: AppDimens.gapS + 4),
          _buildReviewCard(
            context,
            'James L.',
            5,
            'Ateno\'s spatial understanding is unparalleled. The automated layout suggestions respected all physical boundaries and architectural constraints.',
          ),
          const SizedBox(height: AppDimens.gapS + 4),
          _buildReviewCard(
            context,
            'Emily R.',
            5,
            'High-fidelity reconstruction without the typical computational overhead. The user interface remains completely frictionless throughout the process.',
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(
    BuildContext context,
    String name,
    int stars,
    String review,
  ) {
    final theme = context.appTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(theme: theme, radius: AppDimens.radiusM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.body.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (index) => Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedStar,
                      size: 14,
                      color: index < stars
                          ? const Color(0xFFFFCC00)
                          : theme.border,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            review,
            style: AppTextStyles.body.copyWith(
              color: theme.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
