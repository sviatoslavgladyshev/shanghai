import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../misc/slide_route.dart';

const double _kDialogRadius = 28.0;
const double _kDialogButtonRadius = 18.0;

/// Pushes [builder] as a centered, fade-scaled overlay dialog (via
/// [FadeOverlayRoute]) instead of the platform dialog routes.
Future<T?> showWidgetDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return Navigator.of(context).push<T>(FadeOverlayRoute<T>(builder: builder));
}

/// Shows the app's standard frosted-glass confirmation dialog — same look
/// as the "Delete Account" prompt (rounded superellipse, glass fill,
/// Cancel + filled action button row). Resolves to `true` if the user
/// confirmed, `false`/`null` otherwise.
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String cancelLabel = 'Отмена',
  bool isDestructive = false,
}) {
  return showWidgetDialog<bool>(
    context: context,
    builder: (_) => _ConfirmDialog(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      isDestructive: isDestructive,
    ),
  );
}

class _ConfirmDialog extends StatelessWidget {
  final String title;
  final String body;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;

  const _ConfirmDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.isDestructive,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return _DialogShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.text.title.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppDimens.gapS),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.text.body.copyWith(
              color: theme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppDimens.gapL),
          Row(
            children: [
              Expanded(
                child: _DialogButton(
                  label: cancelLabel,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: AppDimens.gapS),
              Expanded(
                child: _DialogButton(
                  label: confirmLabel,
                  filled: true,
                  isDestructive: isDestructive,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogShell extends StatelessWidget {
  final Widget child;

  const _DialogShell({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final glassFill = theme.isDark
        ? const Color(0x2E000000)
        : const Color(0xE8FFFFFF);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: ColoredBox(
          color: AppColors.overlay,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.gapL),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppDimens.dialogMaxWidth,
                ),
                child: GestureDetector(
                  onTap: () {},
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_kDialogRadius),
                      boxShadow: [
                        BoxShadow(
                          color: theme.shadow.withValues(
                            alpha: theme.isDark ? 0.45 : 0.16,
                          ),
                          blurRadius: theme.isDark ? 28 : 32,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(_kDialogRadius),
                      border: Border.all(
                        color: theme.isDark
                            ? const Color(0x42FFFFFF)
                            : theme.glassBorder,
                        width: 0.9,
                      ),
                    ),
                    child: LiquidGlass.withOwnLayer(
                      settings: theme.cleanGlassSettings(
                        thickness: theme.isDark ? 22 : 14,
                        blur: theme.isDark ? 20 : 16,
                        glassColor: glassFill,
                      ),
                      shape: const LiquidRoundedSuperellipse(
                        borderRadius: _kDialogRadius,
                      ),
                      clipBehavior: Clip.none,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_kDialogRadius),
                        child: Padding(
                          padding: const EdgeInsets.all(AppDimens.gapL),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool isDestructive;

  const _DialogButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.isDestructive = false,
  });

  @override
  State<_DialogButton> createState() => _DialogButtonState();
}

class _DialogButtonState extends State<_DialogButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    final Color glassColor;
    final Color? overlayColor;
    final Color fg;
    if (widget.filled) {
      final tint = widget.isDestructive ? theme.destructive : theme.primary;
      glassColor = tint.withValues(alpha: _pressed ? 0.72 : 0.58);
      overlayColor = tint.withValues(alpha: _pressed ? 0.94 : 0.88);
      fg = const Color(0xFFFFFFFF);
    } else {
      glassColor = _pressed
          ? theme.glassCardPressed
          : (theme.isDark ? const Color(0x24000000) : theme.glassCard);
      overlayColor = null;
      fg = theme.textPrimary;
    }

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: AppMotion.micro,
        child: Container(
          height: AppDimens.buttonHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kDialogButtonRadius),
            boxShadow: widget.filled
                ? []
                : [
                    BoxShadow(
                      color: theme.shadow.withValues(
                        alpha: theme.isDark ? 0.28 : 0.1,
                      ),
                      blurRadius: _pressed ? 8 : 14,
                      offset: Offset(0, _pressed ? 2 : 6),
                    ),
                  ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kDialogButtonRadius),
            border: Border.all(
              color: widget.filled
                  ? const Color(0x00000000)
                  : (theme.isDark
                        ? const Color(0x42FFFFFF)
                        : theme.glassBorder),
              width: 0.9,
            ),
          ),
          child: LiquidGlass.withOwnLayer(
            settings: theme.cleanGlassSettings(
              thickness: _pressed ? 18 : 14,
              blur: _pressed ? 16 : 12,
              glassColor: glassColor,
            ),
            shape: const LiquidRoundedSuperellipse(
              borderRadius: _kDialogButtonRadius,
            ),
            clipBehavior: Clip.none,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_kDialogButtonRadius),
              child: DecoratedBox(
                decoration: BoxDecoration(color: overlayColor),
                child: Align(
                  alignment: Alignment.center,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.text.label.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
