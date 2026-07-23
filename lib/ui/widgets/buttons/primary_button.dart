import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// shadcn-style primary button backed by [FButton].
///
/// Full-width by default. Supports a `destructive` variant and a `isLoading` state.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isDestructive;
  final bool isLoading;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return FButton(
      onPress: isLoading ? null : onPressed,
      variant: isDestructive ? FButtonVariant.destructive : FButtonVariant.primary,
      size: FButtonSizeVariant.md,
      child: isLoading
          ? const FCircularProgress()
          : Text(label),
    );
  }
}
