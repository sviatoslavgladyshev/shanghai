import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';

class BetaLabel extends StatelessWidget {
  const BetaLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Text(
      'beta',
      style: TextStyle(
        fontSize: 7,
        fontWeight: FontWeight.w700,
        color: theme.accent,
        letterSpacing: 0.1,
      ),
    );
  }
}

class DesignResultSegmentedControl extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const DesignResultSegmentedControl({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.muted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.border, width: 1),
      ),
      child: Row(
        children: [
          _buildSegment(context, 0, 'Details'),
          _buildSegment(context, 1, '3D View', isBeta: true),
        ],
      ),
    );
  }

  Widget _buildSegment(
    BuildContext context,
    int index,
    String label, {
    bool isBeta = false,
  }) {
    final theme = context.appTheme;
    final isSelected = selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => onSelect(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? theme.card : const Color(0x00000000),
            borderRadius: BorderRadius.circular(7),
            border: isSelected
                ? Border.all(color: theme.border, width: 1)
                : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: theme.shadow,
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? theme.textPrimary : theme.textSecondary,
                  ),
                ),
                if (isBeta) ...[
                  const SizedBox(width: 3),
                  Transform.translate(
                    offset: const Offset(0, -5),
                    child: const BetaLabel(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
