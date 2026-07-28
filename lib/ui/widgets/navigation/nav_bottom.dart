import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../grids/tabs_list.dart';

/// Floating liquid-glass bottom navigation capsule. The active tab's glass
/// selection pill is the sole interactive "dragger" — it tracks touch and
/// horizontal drag directly, growing subtly while pressed/held.
class CustomBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final GestureDragEndCallback? onHorizontalDragEnd;
  final ValueChanged<int>? onHorizontalDragUpdateIndex;
  final List<String> labels;
  final List<TabIconBuilder>? icons;

  /// Per-tab unread counts (same length as [labels]). Zero/null hides badge.
  final List<int>? badgeCounts;

  /// Optional screen-reader labels that override [labels] (e.g. include unread).
  final List<String>? semanticLabels;
  final Color backgroundColor;
  final Color selectedColor;
  final Color unselectedColor;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onHorizontalDragEnd,
    this.onHorizontalDragUpdateIndex,
    required this.labels,
    this.icons,
    this.badgeCounts,
    this.semanticLabels,
    this.backgroundColor = AppColors.white,
    this.selectedColor = AppColors.textPrimary,
    this.unselectedColor = AppColors.textMuted,
  });

  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  static const double _barHeight = 64;
  static const double _barRadius = 34;
  static const double _indicatorInset = 4;
  static const double _indicatorVerticalInset = 4;

  // How much the active pill inflates while pressed/dragged — a modest
  // "liquid" stretch, not a button-style pop (kept well under 1.2x).
  static const double _pillPressedGrowth = 1.12;

  // Raw, unanimated left offset of the indicator pill while a drag is in
  // progress — kept in sync with the finger so the highlight tracks it
  // smoothly instead of snapping between fixed tab slots.
  double? _dragLeft;

  // Index of the tab currently pressed down, driving the subtle pressed
  // look on the tab icon and the active pill.
  int? _pressedIndex;

  bool get _isActive => _pressedIndex != null || _dragLeft != null;

  @override
  Widget build(BuildContext context) {
    if (widget.labels.isEmpty) return const SizedBox.shrink();

    final theme = context.appTheme;
    final selectedFg = widget.selectedColor == AppColors.textPrimary
        ? theme.textPrimary
        : widget.selectedColor;
    // Use the darker `textSecondary` token rather than `textMuted` here —
    // at the bar's small label/icon size, `textMuted` reads too low-contrast
    // against the frosted glass background to tell unselected tabs apart.
    final unselectedFg = widget.unselectedColor == AppColors.textMuted
        ? theme.textSecondary
        : widget.unselectedColor;
    final selectedItemColor = theme.isDark ? AppColors.white : selectedFg;
    final fallbackUnselectedColor = theme.isDark
        ? AppColors.white.withValues(alpha: 0.78)
        : unselectedFg;
    final glassColor = theme.isDark
        ? const Color(0xFF080A0D)
        : widget.backgroundColor;

    return LayoutBuilder(
      builder: (context, constraints) {
        final preferredWidth = widget.labels.length >= 4
            ? 360.0
            : (widget.labels.length <= 2 ? 206.0 : 248.0);
        final maxWidth = constraints.maxWidth.isFinite
            ? (constraints.maxWidth - 32).clamp(0.0, double.infinity)
            : preferredWidth;
        final barWidth = preferredWidth.clamp(0.0, maxWidth).toDouble();
        final tabWidth = barWidth / widget.labels.length;
        final selectedIndex = widget.currentIndex
            .clamp(0, widget.labels.length - 1)
            .toInt();

        final minLeft = _indicatorInset;
        final maxLeft = barWidth - tabWidth + _indicatorInset;
        final restingLeft = (selectedIndex * tabWidth + _indicatorInset).clamp(
          minLeft,
          maxLeft,
        );
        final indicatorLeft = (_dragLeft ?? restingLeft).clamp(
          minLeft,
          maxLeft,
        );

        final restPillWidth = tabWidth - (_indicatorInset * 2);
        final restPillHeight = _barHeight - (_indicatorVerticalInset * 2);
        final currentPillWidth = _isActive
            ? restPillWidth * _pillPressedGrowth
            : restPillWidth;
        final currentPillHeight = _isActive
            ? restPillHeight * _pillPressedGrowth
            : restPillHeight;

        // Grow the pill from its own center (not its top-left corner) so it
        // inflates outward evenly, including a slight bulge past the bar's
        // top/bottom edge, rather than just expanding downward.
        final pillCenterX = indicatorLeft + restPillWidth / 2;
        final pillCenterY = _barHeight / 2;
        final currentPillLeft = pillCenterX - currentPillWidth / 2;
        final currentPillTop = pillCenterY - currentPillHeight / 2;

        return Center(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: (details) {
              final pointerLeft = (details.localPosition.dx - tabWidth / 2)
                  .clamp(minLeft, maxLeft);
              setState(() => _dragLeft = pointerLeft);

              if (widget.onHorizontalDragUpdateIndex != null) {
                final rawIndex = ((pointerLeft - _indicatorInset) / tabWidth)
                    .round();
                final clamped = rawIndex.clamp(0, widget.labels.length - 1);
                widget.onHorizontalDragUpdateIndex!(clamped);
              }
            },
            onHorizontalDragEnd: (details) {
              setState(() => _dragLeft = null);
              widget.onHorizontalDragEnd?.call(details);
            },
            onHorizontalDragCancel: () => setState(() => _dragLeft = null),
            child: SizedBox(
              width: barWidth,
              height: _barHeight,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_barRadius),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadow.withValues(
                        alpha: theme.isDark ? 0.42 : 0.16,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: AppColors.white.withValues(
                        alpha: theme.isDark ? 0.05 : 0.4,
                      ),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_barRadius),
                  border: Border.all(
                    color: theme.isDark
                        ? const Color(0x52FFFFFF)
                        : theme.glassBorder,
                    width: 1,
                  ),
                ),
                child: LiquidGlass.withOwnLayer(
                  settings: LiquidGlassSettings(
                    thickness: 18,
                    blur: 24,
                    glassColor: glassColor.withValues(
                      alpha: theme.isDark ? 0.36 : 0.42,
                    ),
                    saturation: theme.isDark ? 1.05 : 1.14,
                    lightIntensity: theme.isDark
                        ? 1.0
                        : theme.glassLightIntensity,
                    ambientStrength: theme.isDark
                        ? 0.5
                        : theme.glassAmbientStrength,
                  ),
                  shape: const LiquidRoundedSuperellipse(
                    borderRadius: _barRadius,
                  ),
                  // Clip.none so the active pill's pressed-state bulge past
                  // the capsule's own top/bottom edge is never cut off.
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
                        child: _buildIndicatorPill(theme, pressed: _isActive),
                      ),
                      Row(
                        children: List.generate(widget.labels.length, (index) {
                          final selected = index == selectedIndex;
                          final itemColor = selected
                              ? selectedItemColor
                              : fallbackUnselectedColor;
                          final icon = _buildIcon(index, itemColor, selected);
                          final pressed = _pressedIndex == index;

                          final semanticLabel =
                              widget.semanticLabels != null &&
                                  index < widget.semanticLabels!.length
                              ? widget.semanticLabels![index]
                              : widget.labels[index];

                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: selected,
                              label: semanticLabel,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.onTap(index),
                                onTapDown: (_) {
                                  // Move (and lock) the highlight onto
                                  // whichever tab is touched immediately on
                                  // press — it shouldn't matter which tab was
                                  // active before, holding here keeps it here.
                                  setState(() {
                                    _pressedIndex = index;
                                    _dragLeft = index * tabWidth + minLeft;
                                  });
                                  if (index != widget.currentIndex) {
                                    widget.onHorizontalDragUpdateIndex?.call(
                                      index,
                                    );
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
                                    scale: pressed ? 1.12 : 1.0,
                                    duration: const Duration(milliseconds: 140),
                                    curve: pressed
                                        ? Curves.easeOut
                                        : Curves.easeOutBack,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        icon,
                                        const SizedBox(height: 2),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              widget.labels[index],
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: itemColor,
                                                fontSize: 10,
                                                fontWeight: selected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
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
            ),
          ),
        );
      },
    );
  }

  Widget _buildIndicatorPill(AppThemeData theme, {required bool pressed}) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: pressed ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: pressed ? Curves.easeOutBack : Curves.easeOut,
      builder: (context, t, _) {
        final settings = LiquidGlassSettings.lerp(
          _pillRestSettings(theme),
          _pillPressedSettings(theme),
          t,
        );

        return LiquidGlass.withOwnLayer(
          settings: settings,
          shape: const LiquidRoundedSuperellipse(borderRadius: 28),
          // Clip.none — the pill is allowed to render its pressed-state
          // glow/specular edge beyond its own resting bounds.
          clipBehavior: Clip.none,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(
                alpha: theme.isDark ? 0.12 : 0.58,
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: theme.isDark
                    ? AppColors.white.withValues(alpha: 0.72)
                    : const Color(0xFFB8C2CE).withValues(alpha: 0.78),
                width: 1,
              ),
            ),
          ),
        );
      },
    );
  }

  // No shadowElevation here at rest or pressed — the active pill reads as
  // glass (blur/highlight/specular), never as a button with a drop shadow.
  LiquidGlassSettings _pillRestSettings(AppThemeData theme) {
    return LiquidGlassSettings(
      thickness: 18,
      blur: 20,
      glassColor: AppColors.white.withValues(alpha: theme.isDark ? 0.34 : 0.84),
      saturation: 1.1,
      lightIntensity: theme.isDark ? 1.0 : 1.45,
      ambientStrength: theme.isDark ? 0.52 : 0.34,
      shadowElevation: 0,
    );
  }

  LiquidGlassSettings _pillPressedSettings(AppThemeData theme) {
    return LiquidGlassSettings(
      thickness: 26,
      blur: 28,
      glassColor: AppColors.white.withValues(alpha: theme.isDark ? 0.44 : 0.94),
      saturation: 1.2,
      lightIntensity: theme.isDark ? 1.18 : 1.7,
      ambientStrength: theme.isDark ? 0.64 : 0.46,
      shadowElevation: 0,
    );
  }

  Widget _buildIcon(int index, Color color, bool selected) {
    final iconBuilder = widget.icons != null && index < widget.icons!.length
        ? widget.icons![index]
        : null;
    final badgeCount =
        widget.badgeCounts != null && index < widget.badgeCounts!.length
        ? widget.badgeCounts![index]
        : 0;
    final badgeLabel = badgeCount > 99
        ? '99+'
        : (badgeCount > 0 ? '$badgeCount' : '');

    Widget icon;
    if (iconBuilder != null) {
      icon = SizedBox(
        width: 22,
        height: 22,
        child: Center(child: iconBuilder(color, selected: selected)),
      );
    } else {
      icon = HugeIcon(
        icon: _iconFor(index, widget.labels[index]),
        size: 20,
        color: color,
      );
    }

    if (badgeCount <= 0) return icon;

    final theme = context.appTheme;
    return SizedBox(
      width: 30,
      height: 26,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(left: 4, bottom: 0, child: icon),
          Positioned(
            top: -2,
            right: -4,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.86,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: Container(
                key: ValueKey<String>(badgeLabel),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: EdgeInsets.symmetric(
                  horizontal: badgeLabel.length > 1 ? 4 : 3,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: theme.accent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.white.withValues(
                      alpha: theme.isDark ? 0.4 : 0.7,
                    ),
                    width: 0.8,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    color: theme.isDark
                        ? const Color(0xFF0B1220)
                        : AppColors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<List<dynamic>> _iconFor(int index, String label) {
    final normalized = label.toLowerCase();
    if (normalized.contains('profile') ||
        normalized.contains('account') ||
        normalized.contains('профиль')) {
      return HugeIcons.strokeRoundedUser;
    }
    if (normalized.contains('design') || normalized.contains('места')) {
      return HugeIcons.strokeRoundedSearch01;
    }
    if (normalized.contains('scan')) return HugeIcons.strokeRoundedCube;
    if (normalized.contains('activity') || normalized.contains('поездк')) {
      return HugeIcons.strokeRoundedRoute01;
    }
    if (normalized.contains('home') || normalized.contains('главн')) {
      return HugeIcons.strokeRoundedHome01;
    }

    switch (index) {
      case 1:
        return HugeIcons.strokeRoundedSearch01;
      case 2:
        return HugeIcons.strokeRoundedRoute01;
      case 3:
        return HugeIcons.strokeRoundedUser;
      default:
        return HugeIcons.strokeRoundedHome01;
    }
  }
}
