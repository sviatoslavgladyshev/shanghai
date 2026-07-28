import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show LightweightLiquidGlass;
import '../../core/theme/theme.dart';

class LiquidGlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final EdgeInsetsGeometry? margin;
  const LiquidGlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 28,
    this.margin,
  });
  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Container(
      width: double.infinity,
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: t.isDark ? 0.28 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LightweightLiquidGlass(
        settings: t.cleanGlassSettings(
          thickness: t.isDark ? 16 : 10,
          blur: t.isDark ? 14 : 12,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            color: t.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: t.glassBorder, width: 0.75),
          ),
          child: child,
        ),
      ),
    );
  }
}

class LiquidGlassCard extends LiquidGlassPanel {
  const LiquidGlassCard({
    super.key,
    required super.child,
    super.padding,
    super.radius,
    super.margin,
  });
}

class LiquidGlassSheet extends LiquidGlassPanel {
  const LiquidGlassSheet({
    super.key,
    required super.child,
    super.padding,
    super.radius = 34,
  });
}

class LiquidGlassButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final List<List<dynamic>>? icon;

  const LiquidGlassButton({
    super.key,
    required this.label,
    this.onTap,
    this.selected = false,
    this.icon,
  });

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final resolvedIcon = widget.icon;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => down = true),
      onTapCancel: widget.onTap == null
          ? null
          : () => setState(() => down = false),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => down = false),
      child: AnimatedScale(
        scale: down ? .97 : 1,
        duration: const Duration(milliseconds: 100),
        child: Opacity(
          opacity: widget.onTap == null ? .5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: widget.selected
                  ? t.accent.withValues(alpha: .2)
                  : t.glassCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: widget.selected ? t.accent : t.glassBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (resolvedIcon != null) ...[
                  HugeIcon(
                    icon: resolvedIcon,
                    size: 20,
                    color: widget.selected ? t.accent : t.textPrimary,
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: t.text.label.copyWith(
                    color: widget.selected ? t.accent : t.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LiquidGlassIconButton extends LiquidGlassButton {
  const LiquidGlassIconButton({
    super.key,
    required super.label,
    super.onTap,
    super.selected,
  });
}

class LiquidGlassStatusBadge extends StatelessWidget {
  final String label;
  const LiquidGlassStatusBadge(this.label, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.accent.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: t.accent.withValues(alpha: .28), width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: t.text.caption.copyWith(
            color: t.accent,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class LiquidGlassUnreadBadge extends StatelessWidget {
  final int count;
  const LiquidGlassUnreadBadge(this.count, {super.key});
  @override
  Widget build(BuildContext context) => count <= 0
      ? const SizedBox.shrink()
      : Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Color(0xFFEF4444),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
}

class LiquidGlassBookingCard extends LiquidGlassCard {
  const LiquidGlassBookingCard({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.fromLTRB(18, 18, 18, 16),
    super.radius = 26,
    super.margin = const EdgeInsets.only(bottom: 0),
  });
}

class LiquidGlassCouponCard extends LiquidGlassCard {
  const LiquidGlassCouponCard({super.key, required super.child});
}

class LiquidGlassConversationCard extends LiquidGlassCard {
  const LiquidGlassConversationCard({super.key, required super.child});
}

class LiquidGlassNotificationCard extends LiquidGlassCard {
  const LiquidGlassNotificationCard({super.key, required super.child});
}

class LiquidGlassMessageBubble extends LiquidGlassPanel {
  const LiquidGlassMessageBubble({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.all(12),
    super.radius = 22,
  });
}

class LiquidGlassMessageComposer extends LiquidGlassPanel {
  const LiquidGlassMessageComposer({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.all(10),
    super.radius = 26,
  });
}

class LiquidGlassSegmentedControl extends LiquidGlassPanel {
  const LiquidGlassSegmentedControl({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.all(5),
    super.radius = 26,
    super.margin,
  });
}

class LiquidGlassTimeSlot extends LiquidGlassButton {
  const LiquidGlassTimeSlot({
    super.key,
    required super.label,
    super.onTap,
    super.selected,
  });
}

class LiquidGlassDatePicker extends LiquidGlassPanel {
  const LiquidGlassDatePicker({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.all(8),
    super.radius = 28,
  });
}

class LiquidGlassNotificationBell extends LiquidGlassButton {
  const LiquidGlassNotificationBell({
    super.key,
    required super.label,
    super.onTap,
  });
}

class LiquidGlassModal extends LiquidGlassSheet {
  const LiquidGlassModal({super.key, required super.child});
}

class LiquidGlassPermissionPrompt extends LiquidGlassCard {
  const LiquidGlassPermissionPrompt({super.key, required super.child});
}
