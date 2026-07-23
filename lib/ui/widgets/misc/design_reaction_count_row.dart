import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/theme.dart';
import '../../../data/models/design.dart';
import 'pill.dart';

/// Read-only like/dislike counts contributed by viewers of a design's public
/// web share page (see `webReactions` on the Firestore design doc). Renders
/// nothing when there are no reactions yet, so it never adds clutter to
/// designs that haven't been shared or reacted to.
class DesignReactionCountRow extends StatelessWidget {
  final DesignReactionCounts counts;
  final double iconSize;

  const DesignReactionCountRow({
    super.key,
    required this.counts,
    this.iconSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (!counts.hasReactions) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (counts.likes > 0)
          AppPill(
            label: '${counts.likes}',
            icon: HugeIcons.strokeRoundedThumbsUp,
            iconColor: AppColors.success,
            iconSize: iconSize,
          ),
        if (counts.likes > 0 && counts.dislikes > 0) const SizedBox(width: 6),
        if (counts.dislikes > 0)
          AppPill(
            label: '${counts.dislikes}',
            icon: HugeIcons.strokeRoundedThumbsDown,
            iconColor: AppColors.destructive,
            iconSize: iconSize,
          ),
      ],
    );
  }
}
