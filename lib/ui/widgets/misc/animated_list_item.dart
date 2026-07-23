import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';

/// Wraps a child widget with a staggered fade + slide-up entrance animation.
class AnimatedListItem extends StatefulWidget {
  final int index;
  final Widget child;

  /// Base delay before this item starts animating (default: 40ms * index).
  final Duration? delay;

  /// Duration of the animation (Apple-style prefers slightly longer but faster-starting).
  final Duration duration;

  /// Vertical offset to slide up from (Subtle 15px is more premium than 20px).
  final double offsetY;

  const AnimatedListItem({
    super.key,
    required this.index,
    required this.child,
    this.delay,
    this.duration = AppMotion.slow,
    this.offsetY = AppMotion.enterOffsetY,
  });

  @override
  State<AnimatedListItem> createState() => _AnimatedListItemState();
}

class _AnimatedListItemState extends State<AnimatedListItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    _opacity = CurvedAnimation(parent: _controller, curve: AppMotion.standard);

    _offset = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.standard));

    final staggerIndex = widget.index.clamp(0, 8);
    final delay =
        widget.delay ??
        Duration(milliseconds: AppMotion.staggerMs * staggerIndex);

    Future.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(offset: _offset.value, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Wraps a child widget with a scale + fade entrance animation.
class AnimatedAppearance extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;

  const AnimatedAppearance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.slow,
  });

  @override
  State<AnimatedAppearance> createState() => _AnimatedAppearanceState();
}

class _AnimatedAppearanceState extends State<AnimatedAppearance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    _opacity = CurvedAnimation(parent: _controller, curve: AppMotion.standard);

    _scale = Tween<double>(
      begin: AppMotion.enterScale,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.standard));

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.scale(scale: _scale.value, child: child),
        );
      },
      child: widget.child,
    );
  }
}
