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
  final String? subtitle;
  final VoidCallback? onTap;
  final bool selected;
  final List<List<dynamic>>? icon;

  const LiquidGlassButton({
    super.key,
    required this.label,
    this.subtitle,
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
    final selected = widget.selected;
    final ink = t.isDark ? AppColors.white : AppColors.black;
    final inkFg = t.isDark ? AppColors.black : AppColors.white;
    final fg = selected ? inkFg : t.textPrimary;
    final subtitle = widget.subtitle;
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
          child: selected
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: t.shadow.withValues(alpha: t.isDark ? .3 : .1),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: _LiquidGlassButtonContent(
                    label: widget.label,
                    subtitle: subtitle,
                    icon: resolvedIcon,
                    foreground: fg,
                    subtitleColor: inkFg.withValues(alpha: 0.72),
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: t.shadow.withValues(alpha: t.isDark ? .3 : .1),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: LightweightLiquidGlass(
                    settings: t.cleanGlassSettings(
                      thickness: 12,
                      blur: 14,
                      glassColor: t.card.withValues(
                        alpha: t.isDark ? .48 : .88,
                      ),
                    ),
                    shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: t.glassCard,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: t.glassControlBorder,
                          width: 0.75,
                        ),
                      ),
                      child: _LiquidGlassButtonContent(
                        label: widget.label,
                        subtitle: subtitle,
                        icon: resolvedIcon,
                        foreground: fg,
                        subtitleColor: t.textSecondary,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _LiquidGlassButtonContent extends StatelessWidget {
  final String label;
  final String? subtitle;
  final List<List<dynamic>>? icon;
  final Color foreground;
  final Color subtitleColor;

  const _LiquidGlassButtonContent({
    required this.label,
    required this.foreground,
    required this.subtitleColor,
    this.subtitle,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: subtitle == null ? 14 : 10,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            HugeIcon(icon: icon!, size: 20, color: foreground),
            const SizedBox(width: 8),
          ],
          if (subtitle == null)
            Text(
              label,
              textAlign: TextAlign.center,
              style: t.text.label.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: t.text.label.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: t.text.caption.copyWith(
                    color: subtitleColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Compact date capsule — liquid glass unselected, black/white ink selected.
class LiquidGlassDayChip extends StatelessWidget {
  final String weekday;
  final String dayLabel;
  final bool selected;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  final double width;

  const LiquidGlassDayChip({
    super.key,
    required this.weekday,
    required this.dayLabel,
    required this.selected,
    this.onTap,
    this.semanticsLabel,
    this.width = 64,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final ink = theme.isDark ? AppColors.white : AppColors.black;
    final inkFg = theme.isDark ? AppColors.black : AppColors.white;
    final fg = selected ? inkFg : theme.textPrimary;
    final muted = selected
        ? inkFg.withValues(alpha: 0.72)
        : theme.textSecondary;

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            weekday,
            style: theme.text.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dayLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.text.label.copyWith(
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel ?? '$weekday $dayLabel',
      child: GestureDetector(
        onTap: onTap,
        child: selected
            ? Container(
                width: width,
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadow.withValues(
                        alpha: theme.isDark ? .3 : .1,
                      ),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: content,
              )
            : Container(
                width: width,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadow.withValues(
                        alpha: theme.isDark ? .3 : .1,
                      ),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: LightweightLiquidGlass(
                  settings: theme.cleanGlassSettings(
                    thickness: 12,
                    blur: 14,
                    glassColor: theme.card.withValues(
                      alpha: theme.isDark ? .48 : .88,
                    ),
                  ),
                  shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.glassCard,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: theme.glassControlBorder,
                        width: 0.75,
                      ),
                    ),
                    child: content,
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
  final bool muted;

  const LiquidGlassStatusBadge(this.label, {super.key, this.muted = false});
  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final fg = muted ? t.textSecondary : t.textPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: muted
            ? t.glassCard.withValues(alpha: t.isDark ? 0.28 : 0.55)
            : (t.isDark ? AppColors.white.withValues(alpha: 0.08) : t.muted),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: t.glassBorder, width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: t.text.caption.copyWith(
            color: fg,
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
  const LiquidGlassCouponCard({
    super.key,
    required super.child,
    super.padding = const EdgeInsets.fromLTRB(18, 18, 18, 16),
    super.radius = 26,
    super.margin = const EdgeInsets.only(bottom: 16),
  });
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
    super.subtitle,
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
