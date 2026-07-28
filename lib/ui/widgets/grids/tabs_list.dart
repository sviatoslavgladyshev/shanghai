import 'package:flutter/widgets.dart';

import '../../../core/theme/icons.dart';

typedef TabIconBuilder = Widget Function(Color color, {bool selected});

class DefaultTabIcon extends StatelessWidget {
  final int iconIndex;
  final Color color;
  final double size;

  const DefaultTabIcon({
    super.key,
    required this.iconIndex,
    required this.color,
    this.size = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    switch (iconIndex) {
      case 0:
        return AppIcons.home(color: color, size: size);
      case 1:
        return AppIcons.person(color: color, size: size);
      case 2:
        return AppIcons.bar(color: color, width: size, height: size * 0.25);
      default:
        return AppIcons.home(color: color, size: size);
    }
  }
}

class TabBuilders {
  TabBuilders._();

  static TabIconBuilder home = (color, {bool selected = false}) =>
      AppIcons.home(color: color, size: 24);

  static TabIconBuilder profile = (color, {bool selected = false}) =>
      AppIcons.person(color: color, size: 24);

  static TabIconBuilder favorite = (color, {bool selected = false}) =>
      AppIcons.heart(color: color, size: 24);

  static TabIconBuilder trips = (color, {bool selected = false}) =>
      AppIcons.trips(color: color, size: 24);

  static TabIconBuilder designs = (color, {bool selected = false}) =>
      AppIcons.designs(color: color, size: 24);

  static TabIconBuilder map = (color, {bool selected = false}) =>
      AppIcons.map(color: color, size: 24);

  static TabIconBuilder search = (color, {bool selected = false}) =>
      AppIcons.search(color: color, size: 24);

  static TabIconBuilder activity = (color, {bool selected = false}) =>
      AppIcons.bar(color: color, width: 24, height: 4);

  static TabIconBuilder viewer3d = (color, {bool selected = false}) =>
      AppIcons.cube3d(color: color, size: 24);
}
