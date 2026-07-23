import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Variant mapping to ForUI's [FBadge] variants.
enum ShadBadgeVariant {
  primary,
  secondary,
  surface,
  outline,
  destructive,
}

/// shadcn/ui-style Badge backed by [FBadge].
class ShadBadge extends StatelessWidget {
  final String label;
  final ShadBadgeVariant variant;
  final double fontSize;
  final Widget? icon;

  const ShadBadge({
    super.key,
    required this.label,
    this.variant = ShadBadgeVariant.secondary,
    this.fontSize = 12,
    this.icon,
  });

  FBadgeVariant get _fVariant {
    switch (variant) {
      case ShadBadgeVariant.primary:
        return FBadgeVariant.primary;
      case ShadBadgeVariant.destructive:
        return FBadgeVariant.destructive;
      case ShadBadgeVariant.outline:
        return FBadgeVariant.outline;
      case ShadBadgeVariant.secondary:
      case ShadBadgeVariant.surface:
        return FBadgeVariant.secondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FBadge(
      variant: _fVariant,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            SizedBox(width: 18, height: 18, child: Center(child: icon)),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}
