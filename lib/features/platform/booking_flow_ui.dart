import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show LightweightLiquidGlass;

import '../../core/theme/theme.dart';
import '../../ui/widgets/buttons/liquid_glass_cta_button.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';

const double _kControlRadius = 28;
const double _kInnerRadius = 24;
const double _kChipRadius = 22;

/// Liquid-glass surface matching booking detail / discovery (no selection shadow).
class _BookingGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double? width;
  final double? height;
  final bool showShadow;

  const _BookingGlassSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = _kControlRadius,
    this.width,
    this.height,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.28 : 0.08,
                  ),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: LightweightLiquidGlass(
        settings: theme.cleanGlassSettings(
          thickness: theme.isDark ? 14 : 10,
          blur: theme.isDark ? 14 : 12,
          glassColor: theme.card.withValues(alpha: theme.isDark ? 0.48 : 0.88),
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          padding: padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.glassControlBorder, width: 0.75),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Selected fill inside a glass track — no shadow, checkmark instead.
class _SelectedFill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final BoxConstraints? constraints;

  const _SelectedFill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.radius = _kChipRadius,
    this.constraints,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      constraints: constraints,
      padding: padding,
      decoration: BoxDecoration(
        color: theme.isDark ? const Color(0x33FFFFFF) : theme.glassCardPressed,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: theme.glassControlBorder, width: 0.75),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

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
        Text(
          businessName,
          style: theme.text.sectionTitle.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: theme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: theme.text.body.copyWith(
            color: theme.textSecondary,
            fontWeight: FontWeight.w400,
          ),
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
          Text(
            title,
            style: theme.text.label.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: theme.textPrimary,
            ),
          ),
          if (contextLabel != null && contextLabel!.trim().isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              contextLabel!,
              style: theme.text.body.copyWith(
                fontWeight: FontWeight.w400,
                color: theme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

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

    final content = scrollable || labels.length > 3
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  _SegmentChip(
                    label: labels[i],
                    selected: i == selectedIndex,
                    onTap: () => onChanged(i),
                    expand: false,
                  ),
                ],
              ],
            ),
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _SegmentChip(
                      label: labels[i],
                      selected: i == selectedIndex,
                      onTap: () => onChanged(i),
                      expand: true,
                    ),
                  ),
                ],
              ],
            ),
          );

    return LiquidGlassSegmentedControl(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(5),
      radius: _kControlRadius,
      child: content,
    );
  }
}

class _SegmentChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool expand;

  const _SegmentChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.expand,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final labelStyle = theme.text.label.copyWith(
      fontSize: 15,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      color: theme.textPrimary,
      height: 1.2,
    );

    final body = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (selected) ...[
          HugeIcon(
            icon: HugeIcons.strokeRoundedTick02,
            size: 16,
            color: theme.textPrimary,
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: selected
            ? _SelectedFill(
                radius: _kInnerRadius,
                constraints: const BoxConstraints(minHeight: 40),
                padding: EdgeInsets.symmetric(
                  horizontal: expand ? 10 : 14,
                  vertical: 10,
                ),
                child: body,
              )
            : Container(
                alignment: Alignment.center,
                constraints: const BoxConstraints(minHeight: 40),
                padding: EdgeInsets.symmetric(
                  horizontal: expand ? 10 : 14,
                  vertical: 10,
                ),
                child: body,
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
    // Extra vertical room so glass shadows / fills are not clipped.
    return SizedBox(
      height: 76,
      child: ListView.separated(
        clipBehavior: Clip.none,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final day = days[index];
          final isSelected =
              day.year == selected.year &&
              day.month == selected.month &&
              day.day == selected.day;
          final prev = index == 0 ? null : days[index - 1];
          final showMonth =
              prev == null || prev.month != day.month || prev.year != day.year;
          return _DateStripItem(
            key: ValueKey('date-${day.year}-${day.month}-${day.day}'),
            day: day,
            selected: isSelected,
            showMonth: showMonth,
            onTap: () => onChanged(day),
          );
        },
      ),
    );
  }
}

class _DateStripItem extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final bool showMonth;
  final VoidCallback onTap;

  const _DateStripItem({
    super.key,
    required this.day,
    required this.selected,
    required this.showMonth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final weekday = BookingPresentation.shortWeekday(day);
    final dayLabel = showMonth
        ? '${day.day} ${BookingPresentation.shortMonth(day)}'
        : '${day.day}';

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          weekday,
          style: theme.text.caption.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          dayLabel,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.text.label.copyWith(
            fontSize: showMonth ? 13 : 18,
            fontWeight: FontWeight.w600,
            color: theme.textPrimary,
          ),
        ),
      ],
    );

    final width = showMonth ? 72.0 : 56.0;

    return Semantics(
      button: true,
      selected: selected,
      label: BookingPresentation.formatDateLong(day),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: selected
            ? _SelectedFill(
                radius: _kChipRadius,
                constraints: BoxConstraints(minWidth: width, minHeight: 58),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: content,
              )
            : _BookingGlassSurface(
                radius: _kChipRadius,
                width: width,
                height: 58,
                showShadow: false,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: content,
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
    return LiquidGlassPanel(
      margin: EdgeInsets.zero,
      radius: _kControlRadius,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                style: theme.text.title.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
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
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Opacity(
        opacity: enabled ? 1 : 0.3,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onTap();
                }
              : null,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: _BookingGlassSurface(
                radius: 18,
                width: 34,
                height: 34,
                showShadow: false,
                child: HugeIcon(icon: icon, size: 16, color: theme.textPrimary),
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
  final String? nextDayLabel;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const BookingTimeSlotOption({
    required this.id,
    required this.timeLabel,
    this.nextDayLabel,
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
        Text(
          title,
          style: theme.text.label.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: theme.textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          contextLine,
          style: theme.text.body.copyWith(
            fontWeight: FontWeight.w400,
            color: theme.textSecondary,
          ),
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
            spacing: 8,
            runSpacing: 8,
            children: slots
                .map(
                  (slot) => _TimeCapsule(key: ValueKey(slot.id), option: slot),
                )
                .toList(),
          ),
      ],
    );
  }
}

class _TimeCapsule extends StatelessWidget {
  final BookingTimeSlotOption option;

  const _TimeCapsule({super.key, required this.option});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled = option.enabled && option.onTap != null;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (option.selected) ...[
          HugeIcon(
            icon: HugeIcons.strokeRoundedTick02,
            size: 15,
            color: theme.textPrimary,
          ),
          const SizedBox(width: 6),
        ],
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              option.timeLabel,
              style: theme.text.label.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: theme.textPrimary,
              ),
            ),
            if (option.nextDayLabel != null) ...[
              const SizedBox(height: 1),
              Text(
                option.nextDayLabel!,
                style: theme.text.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: theme.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ],
    );

    return Semantics(
      button: true,
      selected: option.selected,
      enabled: enabled,
      label: [
        option.timeLabel,
        if (option.nextDayLabel != null) option.nextDayLabel!,
        if (option.selected) 'selected',
      ].join(', '),
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: GestureDetector(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  option.onTap!();
                }
              : null,
          child: option.selected
              ? _SelectedFill(
                  radius: _kChipRadius,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 72,
                    minHeight: 44,
                  ),
                  child: content,
                )
              : _BookingGlassSurface(
                  radius: _kChipRadius,
                  showShadow: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 72,
                      minHeight: 20,
                    ),
                    child: content,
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
      child: LiquidGlassCard(
        margin: EdgeInsets.zero,
        radius: _kControlRadius,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.text.label.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              service,
              style: theme.text.title.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              location,
              style: theme.text.body.copyWith(
                fontWeight: FontWeight.w500,
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              date,
              style: theme.text.body.copyWith(
                fontWeight: FontWeight.w500,
                color: theme.textPrimary,
              ),
            ),
            if (time != null && time!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                time!,
                style: theme.text.title.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: theme.textPrimary,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              guests,
              style: theme.text.body.copyWith(
                fontWeight: FontWeight.w500,
                color: theme.textPrimary,
              ),
            ),
            if (price != null && price!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                price!,
                style: theme.text.title.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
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

class BookingConfirmationFooter extends StatelessWidget {
  final String label;
  final bool enabled;
  final bool submitting;
  final String? hint;
  final VoidCallback? onConfirm;

  static const double _buttonHeight = 52;
  static const double _outerPadding = 8;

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
        12;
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hint != null && hint!.isNotEmpty) ...[
              Text(hint!, textAlign: TextAlign.center, style: theme.text.body),
              const SizedBox(height: 8),
            ],
            _BookingGlassSurface(
              radius: _kControlRadius,
              padding: const EdgeInsets.all(6),
              child: LiquidGlassCtaButton(
                text: label,
                isLoading: submitting,
                solidFill: true,
                liveGlass: false,
                height: _buttonHeight,
                borderRadius: 22,
                glassRimWidth: 0,
                onTap: enabled && !submitting ? onConfirm : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
