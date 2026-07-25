import 'package:flutter/widgets.dart';

import 'motion.dart';

class AppTransitions {
  AppTransitions._();

  static Widget fade({
    required Widget child,
    required Animation<double> animation,
  }) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasize,
      reverseCurve: AppMotion.exit,
    );
    return FadeTransition(opacity: curved, child: child);
  }

  static Widget fadeSlide({
    required Widget child,
    required Animation<double> animation,
    Offset begin = const Offset(0, 0.02),
  }) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasize,
      reverseCurve: AppMotion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }

  static AnimatedSwitcherTransitionBuilder fadeSwitcher({
    double beginScale = AppMotion.enterScale,
  }) {
    return (child, animation) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.emphasize,
        reverseCurve: AppMotion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: beginScale, end: 1.0).animate(curved),
          child: child,
        ),
      );
    };
  }

  static AnimatedSwitcherTransitionBuilder fadeSlideSwitcher({
    Offset begin = const Offset(0, 0.02),
  }) {
    return (child, animation) =>
        fadeSlide(child: child, animation: animation, begin: begin);
  }

  /// Auth ↔ home handoff: outgoing clears first, incoming settles in after.
  static AnimatedSwitcherTransitionBuilder authSessionHandoff({
    Offset begin = const Offset(0, 0.04),
  }) {
    return (child, animation) {
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.30, 1.0, curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.0, 0.42, curve: Curves.easeInCubic),
      );
      final slide = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.0, 0.50, curve: Curves.easeInCubic),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(begin: begin, end: Offset.zero).animate(slide),
          child: child,
        ),
      );
    };
  }
}
