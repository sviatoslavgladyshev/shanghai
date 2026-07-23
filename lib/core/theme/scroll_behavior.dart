import 'package:flutter/widgets.dart';

class AppScrollBehavior extends ScrollBehavior {
  const AppScrollBehavior();

  static const ScrollPhysics physics = BouncingScrollPhysics();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => physics;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
