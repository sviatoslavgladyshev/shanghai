import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';
import '../../../data/onboarding_data.dart';

class SatisfactionSlider extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final List<SatisfactionOption> options;

  const SatisfactionSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.options,
  });

  @override
  State<SatisfactionSlider> createState() => _SatisfactionSliderState();
}

class _SatisfactionSliderState extends State<SatisfactionSlider> {
  bool _isTapped = false; // Tracks if the user is pressing the thumb

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final idx = (widget.value - 1).round().clamp(0, widget.options.length - 1);
    final currentOption = widget.options[idx];

    return Padding(
      padding: const EdgeInsets.only(top: 24, left: 16, right: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: HugeIcon(
              key: ValueKey(idx),
              icon: currentOption.icon,
              size: 80,
              color: currentOption.color,
            ),
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              currentOption.label,
              key: ValueKey(idx),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: theme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 48),
          _buildCustomSlider(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.options.first.label,
                  style: TextStyle(fontSize: 11, color: theme.textMuted),
                ),
                Text(
                  widget.options.last.label,
                  style: TextStyle(fontSize: 11, color: theme.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomSlider() {
    final theme = context.appTheme;
    final int divisions = widget.options.length - 1;
    const double min = 1.0;
    final double max = widget.options.length.toDouble();
    final idleThumbColor = theme.isDark ? const Color(0xFFEDEDED) : theme.card;
    final activeThumbColor = theme.isDark
        ? const Color(0xFFDADADA)
        : theme.muted;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        const thumbSize = 28.0;
        const trackHeight = 6.0;

        // sidePadding prevents edge clipping
        const double sidePadding = 8.0;
        final usableWidth = maxWidth - thumbSize - (sidePadding * 2);

        final fraction = ((widget.value - min) / (max - min)).clamp(0.0, 1.0);
        final thumbLeft = (fraction * usableWidth) + sidePadding;
        final activeTrackWidth = thumbLeft + (thumbSize / 2);

        void handleDrag(double dx) {
          double dragFraction =
              (dx - (thumbSize / 2) - sidePadding) / usableWidth;
          dragFraction = dragFraction.clamp(0.0, 1.0);

          double step = 1.0 / divisions;
          double snappedFraction = (dragFraction / step).round() * step;
          double newValue = min + (snappedFraction * (max - min));

          if (newValue != widget.value) {
            HapticFeedback.selectionClick();
            widget.onChanged(newValue);
          }
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            setState(() => _isTapped = true);
            handleDrag(details.localPosition.dx);
          },
          onPanUpdate: (details) => handleDrag(details.localPosition.dx),
          onPanEnd: (_) => setState(() => _isTapped = false),
          onPanCancel: () => setState(() => _isTapped = false),
          onTapDown: (details) {
            setState(() => _isTapped = true);
            handleDrag(details.localPosition.dx);
          },
          onTapUp: (_) => setState(() => _isTapped = false),
          child: SizedBox(
            height: thumbSize + 10,
            width: maxWidth,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Track Background
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: sidePadding),
                  height: trackHeight,
                  width: maxWidth - (sidePadding * 2),
                  decoration: BoxDecoration(
                    color: theme.border.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(trackHeight / 2),
                  ),
                ),
                // Active Track
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: sidePadding),
                  height: trackHeight,
                  width: (activeTrackWidth - sidePadding).clamp(0, maxWidth),
                  decoration: BoxDecoration(
                    color: theme.primary,
                    borderRadius: BorderRadius.circular(trackHeight / 2),
                  ),
                ),
                // The Thumb
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeOutCubic,
                  left: thumbLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      color: _isTapped ? activeThumbColor : idleThumbColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _isTapped
                            ? theme.primary.withValues(alpha: 0.3)
                            : theme.border.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: theme.shadowSoft,
                          blurRadius: _isTapped ? 4 : 2,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
