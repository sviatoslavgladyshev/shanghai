import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';

class DesignGenerationStages extends StatelessWidget {
  final int stageIndex;
  final bool isFailed;
  final List<String> stages;

  const DesignGenerationStages({
    super.key,
    required this.stageIndex,
    this.isFailed = false,
    this.stages = const [
      'Picture taken',
      'Designing room',
      'Creating 3D',
      'Complete',
    ],
  });

  @override
  Widget build(BuildContext context) {
    final clampedIndex = stageIndex.clamp(0, stages.length - 1);
    final activeColor = isFailed
        ? context.appTheme.accent
        : context.appTheme.primary;
    final doneColor = isFailed
        ? context.appTheme.accent
        : const Color(0xFF1FA36A);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: List.generate(stages.length, (index) {
          final isDone = index < clampedIndex;
          final isCurrent = index == clampedIndex;
          final bgColor = isDone
              ? doneColor.withValues(alpha: 0.9)
              : (isCurrent
                    ? activeColor.withValues(alpha: 0.86)
                    : context.appTheme.muted.withValues(alpha: 0.95));
          final borderColor = context.appTheme.background.withValues(alpha: 0.3);
          final textColor = isDone || isCurrent
              ? AppColors.white
              : context.appTheme.textSecondary.withValues(alpha: 0.95);
          final label = isDone ? '✓ ${stages[index]}' : stages[index];

          return Expanded(
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: bgColor,
                border: Border(
                  right: index == stages.length - 1
                      ? BorderSide.none
                      : BorderSide(color: borderColor, width: 1),
                ),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 11,
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
