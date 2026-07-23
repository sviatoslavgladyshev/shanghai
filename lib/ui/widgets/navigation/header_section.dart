import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';

/// shadcn-style section header with an optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Padding(
      padding:
          padding ??
          const EdgeInsets.symmetric(
            horizontal: AppDimens.gapM,
            vertical: AppDimens.gapS,
          ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: AppTextStyles.sectionTitle.copyWith(
              color: theme.textPrimary,
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  actionLabel!,
                  style: AppTextStyles.label.copyWith(
                    color: theme.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
