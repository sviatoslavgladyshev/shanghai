import 'package:flutter/widgets.dart';
import 'button_custom.dart';

/// shadcn/ui-style Button with multiple variant support.
///
/// Variants:
///   - **Primary** (default): slate-900 bg, white text
///   - **Secondary** (`isSecondary`): white bg, slate border, dark text
///   - **Outline** (`isOutline`): transparent bg, slate border, dark text
///   - **Ghost** (`isGhost`): transparent bg, dark text, no border
class ShadButton extends StatefulWidget {
  final VoidCallback? onTap;
  final String text;
  final Widget? icon;
  final bool isLoading;
  final bool isSecondary;
  final bool isOutline;
  final bool isGhost;

  const ShadButton({
    required this.text,
    this.onTap,
    this.icon,
    this.isLoading = false,
    this.isSecondary = false,
    this.isOutline = false,
    this.isGhost = false,
    super.key,
  });

  @override
  State<ShadButton> createState() => _ShadButtonState();
}

class _ShadButtonState extends State<ShadButton> {
  @override
  Widget build(BuildContext context) {
    final variant = widget.isGhost
        ? ButtonVariant.ghost
        : widget.isOutline
        ? ButtonVariant.outline
        : widget.isSecondary
        ? ButtonVariant.secondary
        : ButtonVariant.primary;

    return AtenoButton(
      label: widget.text,
      onTap: widget.onTap,
      iconWidget: widget.icon,
      isLoading: widget.isLoading,
      variant: variant,
      iconLeading: true,
      useHaptics: false,
    );
  }
}
