import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import '../../../core/theme/theme.dart';

class ShadTabItem {
  final String label;
  final Widget? icon;

  const ShadTabItem({required this.label, this.icon});
}

/// A segmented tab-selector bar backed by [FButton] triggers.
///
/// Pure selector — the caller controls the displayed content per tab.
class ShadTabs extends StatelessWidget {
  final List<ShadTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final EdgeInsets margin;

  const ShadTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: theme.muted,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++)
            Expanded(
              child: _ShadTabTrigger(
                item: items[i],
                isActive: selectedIndex == i,
                onTap: () => onChanged(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShadTabTrigger extends StatelessWidget {
  final ShadTabItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _ShadTabTrigger({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    // Active indicator is an animated overlay behind the FButton.ghost trigger.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: isActive ? theme.card : const Color(0x00000000),
        borderRadius: BorderRadius.circular(22),
        border: isActive ? Border.all(color: theme.border) : null,
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: theme.shadowSoft,
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: FButton(
        onPress: onTap,
        variant: FButtonVariant.ghost,
        size: FButtonSizeVariant.sm,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.icon != null) ...[item.icon!, const SizedBox(width: 5)],
            Text(
              item.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                color: isActive ? theme.textPrimary : theme.textMuted,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
