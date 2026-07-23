import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';
import '../misc/button_custom.dart';
import '../../../core/theme/colors.dart';
import '../../../data/onboarding_data.dart';

class ActionsButtonQuestions extends StatelessWidget {
  final int questionStep;
  final VoidCallback prevQuestionStep;
  final VoidCallback nextQuestionStep;
  final bool canProceedQuestion;

  const ActionsButtonQuestions({
    super.key,
    required this.questionStep,
    required this.prevQuestionStep,
    required this.nextQuestionStep,
    required this.canProceedQuestion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          if (questionStep > 0) ...[
            AtenoButton(
              iconOnly: true,
              isFullWidth: false,
              iconWidget: HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, size: 16, color: AppColors.primary),
              variant: ButtonVariant.outline,
              onTap: prevQuestionStep,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: AtenoButton(
                label: questionStep == onboardingQuestions.length - 1 ? 'Try Scan' : 'Continue',
              icon: questionStep == onboardingQuestions.length - 1 ? HugeIcons.strokeRoundedCamera01 : HugeIcons.strokeRoundedArrowRight01,
              onTap: canProceedQuestion ? nextQuestionStep : null,
            ),
          ),
        ],
      ),
    );
  }}
