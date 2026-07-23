import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../buttons/liquid_glass_cta_button.dart';
import 'section_card.dart';

class UsageLimitCard extends StatelessWidget {
  final int used;
  final int total;
  final String title;
  final String subtitle;
  final String? trailingLabel;
  final bool showProgress;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final List<List<dynamic>>? actionIcon;
  final VoidCallback? onTap;

  const UsageLimitCard({
    super.key,
    required this.used,
    required this.total,
    this.title = 'Usage Limit',
    this.subtitle = 'Monthly scan allowance',
    this.trailingLabel,
    this.showProgress = true,
    this.actionLabel,
    this.onActionTap,
    this.actionIcon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final hasServerLimit = total > 0;
    final safeTotal = hasServerLimit ? total : 1;
    final isExceeded = hasServerLimit && used >= safeTotal;
    final clampedUsed = hasServerLimit ? used.clamp(0, safeTotal) : 0;
    final progress = showProgress && hasServerLimit
        ? clampedUsed / safeTotal
        : 0.0;
    final showAction =
        actionLabel != null &&
        actionLabel!.trim().isNotEmpty &&
        onActionTap != null;

    final card = SectionCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      liquidGlass: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.body.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: theme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                trailingLabel ??
                    (!hasServerLimit
                        ? 'Syncing'
                        : (isExceeded
                              ? 'Exceeded'
                              : '$clampedUsed / $safeTotal')),
                style: AppTextStyles.caption.copyWith(
                  color: isExceeded ? theme.destructive : theme.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          if (showProgress) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.radiusFull),
              child: Container(
                height: 8,
                color: theme.muted,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: progress <= 0
                      ? const SizedBox.shrink()
                      : ColoredBox(
                          color: (isExceeded
                              ? theme.destructive
                              : theme.primary),
                        ),
                ),
              ),
            ),
          ],
          if (showAction) ...[
            const SizedBox(height: 14),
            LiquidGlassCtaButton(
              text: actionLabel!,
              onTap: onActionTap,
              icon: actionIcon,
              height: 44,
              borderRadius: 20,
              solidFill: true,
              // Keep this static in the scrolling home feed; the upgrade
              // affordance should feel instant, not re-render through a live
              // backdrop pass every frame.
              liveGlass: false,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return card;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}
