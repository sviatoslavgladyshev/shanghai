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
}
