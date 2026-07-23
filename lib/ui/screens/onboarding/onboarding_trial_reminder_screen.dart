// File: lib/components/onboarding_pages/trial_reminder_onboarding.dart

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/misc/ateno_circle_icon.dart';
import 'onboarding_step_scaffold.dart';

class TrialReminderOnboarding extends StatelessWidget {
  final VoidCallback onContinue;

  const TrialReminderOnboarding({super.key, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    return OnboardingStepScaffold(
      contentPadding: const EdgeInsets.fromLTRB(
        AppDimens.gapXL,
        64,
        AppDimens.gapXL,
        AppDimens.gapXL,
      ),
      footer: LiquidGlassCtaButton(
        text: 'Continue',
        light: true,
        onTap: onContinue,
      ),
      child: Column(
        children: [
          AtenoCircleIcon(
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedNotification01,
              size: 36,
              color: Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: AppDimens.gapXL),
          Text(
            'What Happens Next',
            textAlign: TextAlign.center,
            style: text.display.copyWith(
              fontSize: 28,
              letterSpacing: -0.6,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppDimens.gapS + 4),
          Text(
            'Your room analysis continues in the app. You can return to your results and related recommendations at any time.',
            textAlign: TextAlign.center,
            style: text.body.copyWith(
              fontSize: 16,
              color: theme.textSecondary,
              height: 1.5,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 48),
          _buildTimeline(context),
        ],
      ),
    );
  }

  Widget _buildTimeline(BuildContext context) {
    return Column(
      children: [
        _buildStep(
          context,
          'Today',
          'Your room analysis is prepared in Ateno.',
          isActive: true,
          isFirst: true,
        ),
        _buildStep(
          context,
          'Soon',
          'You can review the design details and related product references.',
          isActive: false,
        ),
        _buildStep(
          context,
          'Anytime',
          'Return whenever you want to revisit the design.',
          isActive: false,
          isLast: true,
        ),
      ],
    );
  }

  Widget _buildStep(
    BuildContext context,
    String title,
    String subtitle, {
    required bool isActive,
    bool isFirst = false,
    bool isLast = false,
  }) {
    final theme = context.appTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline Track
          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: isActive ? theme.accent : theme.border,
                  shape: BoxShape.circle,
                  border: isActive
                      ? Border.all(color: theme.background, width: 2)
                      : null,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: theme.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 20),
          // Text Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.body.copyWith(
                    color: theme.textSecondary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                if (!isLast) const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
