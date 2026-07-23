import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';

class AppActionRow extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool enabled;
  final bool emphasized;
  final bool destructive;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final EdgeInsetsGeometry padding;

  const AppActionRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.enabled = true,
    this.emphasized = false,
    this.destructive = false,
    this.titleStyle,
    this.subtitleStyle,
    this.padding =
        const EdgeInsets.symmetric(horizontal: AppDimens.gapM, vertical: 14),
  });

  @override
  State<AppActionRow> createState() => _AppActionRowState();
}

class _AppActionRowState extends State<AppActionRow> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final titleColor = widget.destructive
        ? theme.destructive
        : widget.emphasized
        ? theme.accent
        : theme.textPrimary;
    final subtitleColor = widget.destructive
        ? theme.destructive
        : theme.textSecondary;

    final defaultTitleStyle =
        AppTextStyles.body.copyWith(
          color: titleColor,
          fontWeight: widget.emphasized ? FontWeight.w600 : FontWeight.w500,
        );
    final defaultSubtitleStyle = AppTextStyles.label.copyWith(
      color: subtitleColor,
      fontWeight: FontWeight.w400,
    );
    final trailing =
        widget.trailing ??
        (widget.showChevron
            ? Text(
                '\u203A',
                style: AppTextStyles.sectionTitle.copyWith(
                  color: widget.destructive ? theme.destructive : theme.textMuted,
                ),
              )
            : null);

    return GestureDetector(
      onTapDown: widget.enabled ? (_) => _setPressed(true) : null,
      onTapUp: widget.enabled ? (_) => _setPressed(false) : null,
      onTapCancel: widget.enabled ? () => _setPressed(false) : null,
      onTap: widget.enabled ? widget.onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        color: _pressed ? theme.muted : const Color(0x00000000),
        padding: widget.padding,
        child: Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: AppDimens.gapS),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.titleStyle ?? defaultTitleStyle,
                  ),
                  if (widget.subtitle != null && widget.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppDimens.gapXS),
                    Text(
                      widget.subtitle!,
                      style: widget.subtitleStyle ?? defaultSubtitleStyle,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppDimens.gapS),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}
