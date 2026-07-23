import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mvp/core/theme/theme.dart';

enum ButtonVariant { primary, secondary, ghost, outline }

class AtenoButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final List<List<dynamic>>? icon;
  final Widget? iconWidget;
  final bool isLoading;
  final ButtonVariant variant;
  final double? width;
  final bool isFullWidth;
  final Color? contentColorOverride;
  final bool iconLeading;
  final bool iconOnly;
  final bool useHaptics;
  final double minHeight;
  final EdgeInsetsGeometry? contentPadding;
  final double iconSize;
  final FButtonSizeVariant size;

  const AtenoButton({
    super.key,
    this.label = '',
    this.onTap,
    this.icon,
    this.iconWidget,
    this.isLoading = false,
    this.variant = ButtonVariant.primary,
    this.width,
    this.isFullWidth = true,
    this.contentColorOverride,
    this.iconLeading = false,
    this.iconOnly = false,
    this.useHaptics = true,
    this.minHeight = 52,
    this.contentPadding,
    this.iconSize = 18,
    this.size = FButtonSizeVariant.lg,
  });

  bool get _isEnabled => onTap != null && !isLoading;

  FButtonVariant get _fVariant {
    switch (variant) {
      case ButtonVariant.primary:
        return FButtonVariant.primary;
      case ButtonVariant.secondary:
        return FButtonVariant.secondary;
      case ButtonVariant.ghost:
        return FButtonVariant.ghost;
      case ButtonVariant.outline:
        return FButtonVariant.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (iconOnly) return _buildIconOnly(context);

    final hasIcon = icon != null || iconWidget != null;

    Widget buildIcon(
      BuildContext context,
      FButtonStyle style,
      TextStyle textStyle,
      IconThemeData iconStyle,
      FCircularProgressStyle progressStyle,
      Widget? child,
    ) {
      final color =
          contentColorOverride ?? iconStyle.color ?? const Color(0xFF000000);
      return iconWidget ?? HugeIcon(icon: icon!, size: iconSize, color: color);
    }

    final showIcon = hasIcon && !isLoading;

    Widget button = FButton(
      onPress: _isEnabled ? onTap : null,
      variant: _fVariant,
      size: size,
      mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      prefixBuilder: showIcon && iconLeading ? buildIcon : null,
      suffixBuilder: showIcon && !iconLeading ? buildIcon : null,
      builder: (ctx, style, textStyle, iconStyle, progressStyle, _) {
        if (isLoading) return const FCircularProgress();

        final textWidget = Text(
          label,
          style: AppTextStyles.button,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          textAlign: TextAlign.center,
        );

        // FButton already wraps the builder's result in its own Flexible
        // inside the Row, so returning the text directly is enough for
        // ellipsis truncation on a full-width label.
        return textWidget;
      },
    );

    if (!isFullWidth && width != null) {
      button = SizedBox(width: width, child: button);
    }

    return button;
  }

  Widget _buildIconOnly(BuildContext context) {
    return FButton.icon(
      onPress: _isEnabled ? onTap : null,
      variant: _fVariant,
      child: isLoading
          ? const FCircularProgress(size: FCircularProgressSizeVariant.sm)
          : Builder(
              builder: (ctx) {
                final iconColor =
                    contentColorOverride ??
                    IconTheme.of(ctx).color ??
                    const Color(0xFF000000);
                if (iconWidget != null) return iconWidget!;
                return HugeIcon(icon: icon!, size: iconSize, color: iconColor);
              },
            ),
    );
  }
}
