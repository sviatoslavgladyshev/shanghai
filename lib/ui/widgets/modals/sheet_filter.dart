import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';

/// A text button that animates on press. Used for actions like "Clear" in sheets.
class PressableText extends StatefulWidget {
  final String text;
  final VoidCallback onTap;

  const PressableText({super.key, required this.text, required this.onTap});

  @override
  State<PressableText> createState() => _PressableTextState();
}

class _PressableTextState extends State<PressableText> {
  bool _isPressed = false;

  Future<void> _handleTap() async {
    setState(() => _isPressed = true);
    HapticFeedback.lightImpact();
    await Future.delayed(AppMotion.instant);
    if (!mounted) return;
    setState(() => _isPressed = false);
    await Future.delayed(AppMotion.micro);
    if (!mounted) return;
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = (width * 0.03).clamp(10.0, 14.0).toDouble();
    final verticalPadding = (width * 0.015).clamp(5.0, 8.0).toDouble();
    final textSize = (width * 0.036).clamp(13.0, 15.0).toDouble();
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.micro,
        curve: AppMotion.standard,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        decoration: BoxDecoration(
          color: _isPressed ? theme.surfaceAlt : const Color(0x00000000),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          widget.text,
          style: AppTextStyles.label.copyWith(
            fontSize: textSize,
            color: _isPressed ? theme.primaryLight : theme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A single option row inside a filter bottom sheet.
class ModalOptionItem extends StatefulWidget {
  final String option;
  final List<List<dynamic>>? icon;
  final bool isSelected;
  final VoidCallback onTap;

  const ModalOptionItem({
    super.key,
    required this.option,
    this.icon,
    this.isSelected = false,
    required this.onTap,
  });

  @override
  State<ModalOptionItem> createState() => _ModalOptionItemState();
}

class _ModalOptionItemState extends State<ModalOptionItem> {
  bool _isPressed = false;

  Future<void> _handleTap() async {
    setState(() => _isPressed = true);
    HapticFeedback.selectionClick();
    await Future.delayed(AppMotion.instant);
    if (!mounted) return;
    widget.onTap();
  }

  void _onTapCancel() => setState(() => _isPressed = false);

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = (width * 0.04).clamp(14.0, 18.0).toDouble();
    final verticalPadding = (width * 0.036).clamp(12.0, 16.0).toDouble();
    final iconSize = (width * 0.048).clamp(16.0, 20.0).toDouble();
    final arrowSize = (width * 0.052).clamp(18.0, 22.0).toDouble();
    final textSize = (width * 0.043).clamp(14.0, 16.0).toDouble();
    final iconGap = (width * 0.026).clamp(8.0, 12.0).toDouble();
    final isSelected = widget.isSelected;
    final rowColor = isSelected ? theme.surfaceAlt : const Color(0x00000000);
    final textColor = _isPressed
        ? theme.textSecondary
        : (isSelected ? theme.primary : theme.textPrimary);

    return GestureDetector(
      onTap: _handleTap,
      onTapCancel: _onTapCancel,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        color: _isPressed ? theme.muted : rowColor,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (widget.icon != null) ...[
                      HugeIcon(
                        icon: widget.icon!,
                        size: iconSize,
                        color: _isPressed
                            ? theme.textSecondary
                            : theme.textMuted,
                      ),
                      SizedBox(width: iconGap),
                    ],
                    Expanded(
                      child: Text(
                        widget.option,
                        style: AppTextStyles.body.copyWith(
                          fontSize: textSize,
                          letterSpacing: -0.2,
                          color: textColor,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                switchInCurve: AppMotion.standard,
                switchOutCurve: AppMotion.exit,
                child: HugeIcon(
                  key: ValueKey(isSelected),
                  icon: isSelected
                      ? HugeIcons.strokeRoundedCheckmarkCircle02
                      : HugeIcons.strokeRoundedArrowRight01,
                  size: arrowSize,
                  color: isSelected
                      ? theme.primary
                      : (_isPressed ? theme.textMuted : theme.border),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
