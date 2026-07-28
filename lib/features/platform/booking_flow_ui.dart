import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/theme.dart';
import '../../ui/widgets/buttons/liquid_glass_cta_button.dart';
import 'booking_ui.dart';

const double _kGlassRadius = 28;
const double _kChipRadius = 22;

Color _inkFill(AppThemeData theme) =>
    theme.isDark ? AppColors.white : AppColors.black;

Color _inkForeground(AppThemeData theme) =>
    theme.isDark ? AppColors.black : AppColors.white;

List<BoxShadow> _glassElevation(AppThemeData theme) => [
  BoxShadow(
    color: theme.shadow.withValues(alpha: theme.isDark ? 0.3 : 0.1),
    blurRadius: 20,
    offset: const Offset(0, 8),
  ),
];

/// Real liquid-glass surface. Selected = solid black/white ink (no accent).
class _InkGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double? width;
  final double? height;
  final bool selected;

  const _InkGlassSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = _kGlassRadius,
    this.width,
    this.height,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    if (selected) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: _inkFill(theme),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: _glassElevation(theme),
        ),
        child: Padding(padding: padding, child: child),
      );
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: _glassElevation(theme),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: theme.cleanGlassSettings(
          thickness: 14,
          blur: 14,
          glassColor: theme.card.withValues(alpha: theme.isDark ? 0.48 : 0.88),
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        clipBehavior: Clip.none,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.glassControlBorder, width: 0.75),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Business name + short subtitle under [AppNavHeader].
class BookingFlowBusinessHeader extends StatelessWidget {
  final String businessName;
  final String subtitle;

  const BookingFlowBusinessHeader({
    super.key,
    required this.businessName,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(businessName, style: theme.text.sectionTitle),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: theme.text.caption.copyWith(color: theme.textSecondary),
        ),
      ],
    );
  }
}

class BookingFlowSection extends StatelessWidget {
  final String title;
  final String? contextLabel;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const BookingFlowSection({
    super.key,
    required this.title,
    required this.child,
    this.contextLabel,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.text.sectionTitle),
          if (contextLabel != null && contextLabel!.trim().isNotEmpty) ...[
            const SizedBox(height: AppDimens.gapXS),
            Text(
              contextLabel!,
              style: theme.text.body.copyWith(color: theme.textSecondary),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Liquid-glass toggle — same pattern as Trips (`_TripsGlassSwitcher`):
/// frosted track + sliding white glass pill. No blue-gray Material track.
/// Long labels fall back to ink glass chips.
class LiquidSegmentedSelector extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool scrollable;

  const LiquidSegmentedSelector({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    final needsRoom =
        scrollable ||
        labels.length > 3 ||
        labels.any((label) => label.trim().length > 20);
    if (needsRoom) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0) const SizedBox(width: AppDimens.gapS),
              _InkOptionChip(
                label: labels[i],
                selected: i == selectedIndex,
                onTap: () => onChanged(i),
              ),
            ],
          ],
        ),
      );
    }
    return _BookingGlassSwitcher(
      labels: labels,
      index: selectedIndex,
      onChanged: onChanged,
    );
  }
}

class _BookingGlassSwitcher extends StatefulWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  const _BookingGlassSwitcher({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  State<_BookingGlassSwitcher> createState() => _BookingGlassSwitcherState();
}

class _BookingGlassSwitcherState extends State<_BookingGlassSwitcher> {
  static const double _height = 52;
  static const double _radius = 26;
  static const double _inset = 4;
  static const double _pillPressedGrowth = 1.06;

  double? _dragLeft;
  int? _pressedIndex;

  bool get _isActive => _pressedIndex != null || _dragLeft != null;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFg = theme.isDark ? AppColors.white : theme.textPrimary;
    final unselectedFg = theme.isDark
        ? AppColors.white.withValues(alpha: 0.72)
        : theme.textSecondary;
    final trackGlass = theme.isDark ? const Color(0xFF080A0D) : theme.card;

    return LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = constraints.maxWidth;
        final count = widget.labels.length;
        final tabWidth = barWidth / count;
        final selectedIndex = widget.index.clamp(0, count - 1).toInt();

        final minLeft = _inset;
        final maxLeft = barWidth - tabWidth + _inset;
        final restingLeft = (selectedIndex * tabWidth + _inset).clamp(
          minLeft,
          maxLeft,
        );
        final indicatorLeft = (_dragLeft ?? restingLeft).clamp(
          minLeft,
          maxLeft,
        );

        final restPillWidth = tabWidth - (_inset * 2);
        final restPillHeight = _height - (_inset * 2);
        final currentPillWidth = _isActive
            ? restPillWidth * _pillPressedGrowth
            : restPillWidth;
        final currentPillHeight = _isActive
            ? restPillHeight * _pillPressedGrowth
            : restPillHeight;

        final pillCenterX = indicatorLeft + restPillWidth / 2;
        final pillCenterY = _height / 2;
        final currentPillLeft = pillCenterX - currentPillWidth / 2;
        final currentPillTop = pillCenterY - currentPillHeight / 2;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            final pointerLeft = (details.localPosition.dx - tabWidth / 2).clamp(
              minLeft,
              maxLeft,
            );
            setState(() => _dragLeft = pointerLeft);
            final rawIndex = ((pointerLeft - _inset) / tabWidth).round().clamp(
              0,
              count - 1,
            );
            if (rawIndex != widget.index) widget.onChanged(rawIndex);
          },
          onHorizontalDragEnd: (_) => setState(() => _dragLeft = null),
          onHorizontalDragCancel: () => setState(() => _dragLeft = null),
          child: Container(
            height: _height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.42 : 0.14,
                  ),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x52FFFFFF)
                    : theme.glassBorder,
                width: 1,
              ),
            ),
            child: LiquidGlass.withOwnLayer(
              settings: theme.cleanGlassSettings(
                thickness: 14,
                blur: 14,
                glassColor: trackGlass.withValues(
                  alpha: theme.isDark ? 0.42 : 0.72,
                ),
              ),
              shape: const LiquidRoundedSuperellipse(borderRadius: _radius),
              clipBehavior: Clip.none,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: Duration(
                      milliseconds: _dragLeft != null ? 90 : 220,
                    ),
                    curve: Curves.easeOutCubic,
                    left: currentPillLeft,
                    top: currentPillTop,
                    width: currentPillWidth,
                    height: currentPillHeight,
                    child: _SwitcherPill(theme: theme, pressed: _isActive),
                  ),
                  Row(
                    children: List.generate(count, (index) {
                      final selected = index == selectedIndex;
                      final pressed = _pressedIndex == index;
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onChanged(index);
                          },
                          onTapDown: (_) {
                            setState(() {
                              _pressedIndex = index;
                              _dragLeft = index * tabWidth + minLeft;
                            });
                            if (index != widget.index) {
                              widget.onChanged(index);
                            }
                          },
                          onTapCancel: () => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          onTapUp: (_) => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          child: Center(
                            child: AnimatedScale(
                              scale: pressed ? 1.06 : 1,
                              duration: const Duration(milliseconds: 140),
                              curve: pressed
                                  ? Curves.easeOut
                                  : Curves.easeOutBack,
                              child: Text(
                                widget.labels[index],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: theme.text.label.copyWith(
                                  color: selected ? selectedFg : unselectedFg,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SwitcherPill extends StatelessWidget {
  final AppThemeData theme;
  final bool pressed;

  const _SwitcherPill({required this.theme, required this.pressed});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: pressed ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: pressed ? Curves.easeOutBack : Curves.easeOut,
      builder: (context, t, _) {
        final settings = LiquidGlassSettings.lerp(
          theme.cleanGlassSettings(
            thickness: 16,
            blur: 14,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.34 : 0.92,
            ),
          ),
          theme.cleanGlassSettings(
            thickness: 20,
            blur: 16,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.44 : 0.98,
            ),
          ),
          t,
        );

        return LiquidGlass.withOwnLayer(
          settings: settings,
          shape: const LiquidRoundedSuperellipse(borderRadius: 22),
          clipBehavior: Clip.none,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(
                alpha: theme.isDark ? 0.12 : 0.58,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.isDark
                    ? AppColors.white.withValues(alpha: 0.72)
                    : theme.glassBorder,
                width: 1,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InkOptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _InkOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fg = selected ? _inkForeground(theme) : theme.textPrimary;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: _InkGlassSurface(
        selected: selected,
        radius: _kChipRadius,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          label,
          style: theme.text.label.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class BookingDateStrip extends StatelessWidget {
  final List<DateTime> days;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  const BookingDateStrip({
    super.key,
    required this.days,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      child: ListView.separated(
        clipBehavior: Clip.none,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppDimens.gapS),
        itemBuilder: (context, index) {
          final day = days[index];
          final isSelected =
              day.year == selected.year &&
              day.month == selected.month &&
              day.day == selected.day;
          final prev = index == 0 ? null : days[index - 1];
          final showMonth =
              prev == null || prev.month != day.month || prev.year != day.year;
          final dayLabel = showMonth
              ? '${day.day} ${BookingPresentation.shortMonth(day)}'
              : '${day.day}';
          return _DateInkChip(
            key: ValueKey('date-${day.year}-${day.month}-${day.day}'),
            weekday: BookingPresentation.shortWeekday(day),
            dayLabel: dayLabel,
            selected: isSelected,
            width: showMonth ? 76 : 64,
            semanticsLabel: BookingPresentation.formatDateLong(day),
            onTap: () => onChanged(day),
          );
        },
      ),
    );
  }
}

class _DateInkChip extends StatelessWidget {
  final String weekday;
  final String dayLabel;
  final bool selected;
  final double width;
  final String semanticsLabel;
  final VoidCallback onTap;

  const _DateInkChip({
    super.key,
    required this.weekday,
    required this.dayLabel,
    required this.selected,
    required this.width,
    required this.semanticsLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fg = selected ? _inkForeground(theme) : theme.textPrimary;
    final muted = selected
        ? _inkForeground(theme).withValues(alpha: 0.72)
        : theme.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: _InkGlassSurface(
          selected: selected,
          radius: _kChipRadius,
          width: width,
          height: 72,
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
        ),
      ),
    );
  }
}

class GuestStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String decreaseLabel;
  final String increaseLabel;

  const GuestStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.decreaseLabel,
    required this.increaseLabel,
    this.min = 1,
    this.max = 12,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final canDec = value > min;
    final canInc = value < max;
    return _InkGlassSurface(
      radius: _kGlassRadius,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          _StepperButton(
            icon: HugeIcons.strokeRoundedMinusSign,
            enabled: canDec,
            semanticLabel: decreaseLabel,
            onTap: () => onChanged(value - 1),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              label: BookingPresentation.formatGuests(value),
              child: Text(
                BookingPresentation.formatGuests(value),
                textAlign: TextAlign.center,
                style: theme.text.sectionTitle.copyWith(
                  color: theme.textPrimary,
                ),
              ),
            ),
          ),
          _StepperButton(
            icon: HugeIcons.strokeRoundedAdd01,
            enabled: canInc,
            semanticLabel: increaseLabel,
            onTap: () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final List<List<dynamic>> icon;
  final bool enabled;
  final String semanticLabel;
  final VoidCallback onTap;

  const _StepperButton({
    required this.icon,
    required this.enabled,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: SizedBox(
        width: 42,
        height: 42,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.26 : 0.055,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: GlassButton.custom(
              width: 36,
              height: 36,
              label: semanticLabel,
              useOwnLayer: true,
              shape: const LiquidOval(),
              settings: theme.cleanGlassSettings(
                thickness: 14,
                blur: 12,
                glassColor: theme.glassControl,
              ),
              interactionScale: 1.04,
              stretch: 0.18,
              glowColor: theme.glassHighlight.withValues(
                alpha: theme.isDark ? 0.12 : 0.35,
              ),
              onTap: enabled
                  ? () {
                      HapticFeedback.selectionClick();
                      onTap();
                    }
                  : () {},
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.glassControlOverlay,
                  border: Border.all(
                    color: theme.glassControlBorder,
                    width: 0.75,
                  ),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: icon,
                    size: 16,
                    color: theme.textPrimary,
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

class BookingTimeSlotOption {
  final String id;
  final String timeLabel;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const BookingTimeSlotOption({
    required this.id,
    required this.timeLabel,
    this.selected = false,
    this.enabled = true,
    this.onTap,
  });
}

class BookingTimeSelector extends StatelessWidget {
  final String title;
  final String contextLine;
  final bool loading;
  final String loadingLabel;
  final String emptyLabel;
  final List<BookingTimeSlotOption> slots;

  const BookingTimeSelector({
    super.key,
    required this.title,
    required this.contextLine,
    required this.loading,
    required this.loadingLabel,
    required this.emptyLabel,
    required this.slots,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.text.sectionTitle),
        const SizedBox(height: AppDimens.gapXS),
        Text(
          contextLine,
          style: theme.text.body.copyWith(color: theme.textSecondary),
        ),
        const SizedBox(height: 12),
        if (loading)
          Text(loadingLabel, style: theme.text.body)
        else if (slots.isEmpty)
          Text(
            emptyLabel,
            style: theme.text.body.copyWith(color: theme.textSecondary),
          )
        else
          Wrap(
            spacing: AppDimens.gapS,
            runSpacing: AppDimens.gapS,
            children: slots
                .map(
                  (slot) => _TimeInkChip(key: ValueKey(slot.id), option: slot),
                )
                .toList(),
          ),
      ],
    );
  }
}

class _TimeInkChip extends StatelessWidget {
  final BookingTimeSlotOption option;

  const _TimeInkChip({super.key, required this.option});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled = option.enabled && option.onTap != null;
    final fg = option.selected ? _inkForeground(theme) : theme.textPrimary;

    return Semantics(
      button: true,
      selected: option.selected,
      enabled: enabled,
      label: option.timeLabel,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: GestureDetector(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  option.onTap!();
                }
              : null,
          child: _InkGlassSurface(
            selected: option.selected,
            radius: _kChipRadius,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(
              option.timeLabel,
              style: theme.text.label.copyWith(
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BookingSummaryCard extends StatelessWidget {
  final String title;
  final String service;
  final String location;
  final String date;
  final String? time;
  final String guests;
  final String? price;

  const BookingSummaryCard({
    super.key,
    required this.title,
    required this.service,
    required this.location,
    required this.date,
    required this.guests,
    this.time,
    this.price,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      container: true,
      label:
          '$title. $service. $location. $date'
          '${time != null ? '. $time' : ''}. $guests'
          '${price != null ? '. $price' : ''}',
      child: _InkGlassSurface(
        radius: _kGlassRadius,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.text.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Text(service, style: theme.text.sectionTitle),
            const SizedBox(height: AppDimens.gapXS),
            Text(location, style: theme.text.body),
            const SizedBox(height: 12),
            Text(date, style: theme.text.body),
            if (time != null && time!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                time!,
                style: theme.text.title.copyWith(color: theme.textPrimary),
              ),
            ],
            const SizedBox(height: 12),
            Text(guests, style: theme.text.body),
            if (price != null && price!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                price!,
                style: theme.text.sectionTitle.copyWith(
                  color: theme.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sticky confirm — transparent chrome, black liquid-glass CTA only.
class BookingConfirmationFooter extends StatelessWidget {
  final String label;
  final bool enabled;
  final bool submitting;
  final String? hint;
  final VoidCallback? onConfirm;

  static const double _buttonHeight = 56;
  static const double _buttonRadius = 28;
  static const double _outerPadding = 12;

  static double scrollBottomPadding(
    BuildContext context, {
    bool hasHint = false,
  }) {
    final safe = MediaQuery.paddingOf(context).bottom;
    final hintBlock = hasHint ? 28.0 : 0.0;
    return _outerPadding +
        hintBlock +
        _buttonHeight +
        _outerPadding +
        safe +
        16;
  }

  const BookingConfirmationFooter({
    super.key,
    required this.label,
    required this.enabled,
    required this.submitting,
    this.hint,
    this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, _outerPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hint != null && hint!.isNotEmpty) ...[
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: theme.text.body.copyWith(color: theme.textSecondary),
              ),
              const SizedBox(height: AppDimens.gapS),
            ],
            LiquidGlassCtaButton(
              text: label,
              isLoading: submitting,
              solidFill: true,
              opaqueFill: true,
              liveGlass: true,
              showBorder: false,
              height: _buttonHeight,
              borderRadius: _buttonRadius,
              glassRimWidth: 0,
              onTap: enabled && !submitting ? onConfirm : null,
            ),
          ],
        ),
      ),
    );
  }
}
