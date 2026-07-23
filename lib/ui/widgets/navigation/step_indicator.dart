import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';

/// shadcn-style step progress bar.
///
/// A row of thin rounded segments that fill dark as the user progresses.
class StepIndicator extends StatelessWidget {
  final int totalSteps;
  final int currentStep;
  final List<String>? stepLabels;

  const StepIndicator({
    super.key,
    required this.totalSteps,
    required this.currentStep,
    this.stepLabels,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.gapM,
        vertical: 10,
      ),
      child: Row(
        children: List.generate(totalSteps, (i) {
          final done = i <= currentStep;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < totalSteps - 1 ? 8 : 0),
              child: AnimatedContainer(
                duration: AppMotion.medium,
                curve: AppMotion.emphasize,
                height: 4,
                decoration: BoxDecoration(
                  color: done ? theme.primary : theme.border,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXS),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
