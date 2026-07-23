import 'package:flutter/widgets.dart';
import 'dart:math' as math;
import '../../../core/theme/colors.dart';

/// A reusable iridescent animated circle that wraps any icon or logo.
///
/// Displays a softly breathing glow behind a white circle surface, with the
/// [child] rendered through a rotating linear gradient ShaderMask.
///
/// Usage:
/// ```dart
/// AtenoCircleIcon(
///   child: AtenoLogo(size: 46, color: Colors.white),
/// )
///
/// AtenoCircleIcon(
///   child: HugeIcon(icon: HugeIcons.strokeRoundedSparkles, size: 46, color: Colors.white),
/// )
/// ```
class AtenoCircleIcon extends StatefulWidget {
  /// The icon or logo to display inside the circle. The [ShaderMask] will
  /// apply the iridescent gradient, so [color] on the child can be set to
  /// [Colors.white] as a placeholder.
  final Widget child;

  /// Diameter of the circle container. Defaults to 96.
  final double size;

  /// Colors used for the rotating gradient ShaderMask over [child]. Defaults
  /// to the Apple Intelligence-style iridescent palette. Pass a single-color
  /// list (or a list of one repeated color) for a flat solid tint — in that
  /// case [child] is given a static [ColorFilter] instead of the rotating
  /// ShaderMask, since there's no hue to animate between.
  final List<Color>? colors;

  /// Colors for the two ambient back-glow shadows. Defaults to a
  /// purple/orange pair matching the iridescent palette.
  final List<Color>? glowColors;

  const AtenoCircleIcon({
    super.key,
    required this.child,
    this.size = 96.0,
    this.colors,
    this.glowColors,
  });

  @override
  State<AtenoCircleIcon> createState() => _AtenoCircleIconState();
}

class _AtenoCircleIconState extends State<AtenoCircleIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  // Apple Intelligence iridescent palette
  static const List<Color> _aiColors = [
    Color(0xFF33C1FF), // Cyan
    Color(0xFFBF5AF2), // Purple
    Color(0xFFFF2D55), // Pink
    Color(0xFFFF9500), // Orange
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.glowColors ?? const [Color(0xFFBF5AF2), Color(0xFFFF9500)];
    // A single repeated color has no hue to rotate between — skip the
    // rotating ShaderMask entirely and tint with a static ColorFilter. The
    // ShaderMask/AnimatedBuilder pair otherwise rebuilds its shader every
    // frame even when the gradient's two stops are identical, which has
    // been observed to cost a visible flash on first paint.
    final flatColor =
        widget.colors != null && widget.colors!.toSet().length <= 1
        ? widget.colors!.first
        : null;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Ambient, softly breathing back-glow
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final breath =
                  (math.sin(_controller.value * 2 * math.pi) + 1) / 2;
              final glowDiameter = (widget.size * 0.625) + (breath * 8);
              return Container(
                width: glowDiameter,
                height: glowDiameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: glow[0].withValues(alpha: 0.15 + breath * 0.15),
                      blurRadius: 24,
                      spreadRadius: 8 + (breath * 4),
                      offset: const Offset(-4, -4),
                    ),
                    BoxShadow(
                      color: glow[1].withValues(alpha: 0.15 + breath * 0.15),
                      blurRadius: 24,
                      spreadRadius: 8 + (breath * 4),
                      offset: const Offset(4, 4),
                    ),
                  ],
                ),
              );
            },
          ),

          // 2. Crisp, elevated white base circle
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF000000).withValues(alpha: 0.04),
                  blurRadius: 16,
                  spreadRadius: 0,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          ),

          // 3. Solid tint (flatColor != null) or iridescent gradient-masked
          // child (default), drawn over the base circle.
          if (flatColor != null)
            ColorFiltered(
              colorFilter: ColorFilter.mode(flatColor, BlendMode.srcIn),
              child: widget.child,
            )
          else
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final angle = _controller.value * 2 * math.pi;
                final alignX = math.cos(angle);
                final alignY = math.sin(angle);
                return ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return LinearGradient(
                      begin: Alignment(alignX, alignY),
                      end: Alignment(-alignX, -alignY),
                      colors: widget.colors ?? _aiColors,
                    ).createShader(bounds);
                  },
                  blendMode: BlendMode.srcIn,
                  child: widget.child,
                );
              },
            ),
        ],
      ),
    );
  }
}
