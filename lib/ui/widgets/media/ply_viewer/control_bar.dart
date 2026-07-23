import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../../core/theme/theme.dart';

class PlyViewerControlBar extends StatelessWidget {
  final double bottomInset;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onLookInside;

  const PlyViewerControlBar({
    super.key,
    required this.bottomInset,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onLookInside,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Positioned(
      bottom: 24 + bottomInset,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: theme.card.withValues(alpha: theme.isDark ? 0.86 : 0.9),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: theme.border.withValues(alpha: 0.9)),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: theme.isDark ? 0.4 : 0.16,
                ),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ControlButton(
                icon: HugeIcons.strokeRoundedPlusSign,
                onTap: onZoomIn,
              ),
              const SizedBox(width: 12),
              _ControlButton(
                icon: HugeIcons.strokeRoundedMinusSign,
                onTap: onZoomOut,
              ),
              const SizedBox(width: 12),
              _ControlButton(
                icon: HugeIcons.strokeRoundedHouse03,
                onTap: onLookInside,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlButton extends StatefulWidget {
  final dynamic icon;
  final VoidCallback onTap;

  const _ControlButton({required this.icon, required this.onTap});

  @override
  State<_ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<_ControlButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: theme.surfaceAlt,
            shape: BoxShape.circle,
            border: Border.all(
              color: theme.border.withValues(alpha: theme.isDark ? 0.75 : 0.9),
            ),
            boxShadow: [
              BoxShadow(
                color: theme.shadowSoft.withValues(
                  alpha: theme.isDark ? 0.35 : 0.16,
                ),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: HugeIcon(
              icon: widget.icon,
              size: 20,
              color: theme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
