import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';

enum OptionCardVariant { iconText, textOnly, iconOnly }

class OptionCard extends StatefulWidget {
  final String? label;
  final List<List<dynamic>>? icon;
  final String? subtitle;
  final OptionCardVariant variant;
  final bool isSelected;
  final VoidCallback? onTap;

  const OptionCard({
    super.key,
    this.label,
    this.icon,
    this.subtitle,
    this.variant = OptionCardVariant.iconText,
    this.isSelected = false,
    this.onTap,
  });

  @override
  State<OptionCard> createState() => _OptionCardState();
}

class _OptionCardState extends State<OptionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    // theme.primary is an inverted background color (black in light mode,
    // near-white in dark mode), so the contrasting on-primary text/icon
    // color is simply theme.background — not a hardcoded white, which would
    // turn invisible on dark mode's near-white selected background.
    final fg = theme.background;
    final fgUnselected = theme.textPrimary;
    final fgSub = theme.textSecondary;
    final foreground = widget.isSelected ? fg : fgUnselected;
    final foregroundSub = widget.isSelected
        ? fg.withValues(alpha: 0.85)
        : fgSub;

    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: widget.isSelected ? theme.primary : const Color(0x00000000),
            borderRadius: BorderRadius.circular(AppDimens.radiusM),
            border: Border.all(
              color: widget.isSelected ? theme.primary : theme.border,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              if (widget.variant != OptionCardVariant.textOnly &&
                  widget.icon != null) ...[
                HugeIcon(icon: widget.icon!, size: 22, color: foreground),
                if (widget.variant == OptionCardVariant.iconText)
                  const SizedBox(width: 12),
              ],
              if (widget.variant != OptionCardVariant.iconOnly &&
                  widget.label != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label!,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          style: TextStyle(color: foregroundSub, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
              if (widget.isSelected)
                HugeIcon(
                  icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                  size: 18,
                  color: foreground,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
