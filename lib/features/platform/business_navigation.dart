import 'package:flutter/widgets.dart';

import '../../data/discovery/business.dart';
import 'platform_route.dart';

/// App-level builders that connect platform features to discovery business
/// screens without a direct platform → discovery import cycle.
typedef BusinessScreenBuilder = Widget Function(Business business);

class BusinessNavigation {
  BusinessNavigation._();

  static BusinessScreenBuilder? detailBuilder;
  static BusinessScreenBuilder? mapBuilder;

  static void configure({
    required BusinessScreenBuilder detail,
    required BusinessScreenBuilder map,
  }) {
    detailBuilder = detail;
    mapBuilder = map;
  }

  static PageRoute<T> detailRoute<T>(Business business) {
    final builder = detailBuilder;
    assert(
      builder != null,
      'BusinessNavigation.configure must run during app bootstrap.',
    );
    return platformRoute<T>(builder!(business));
  }

  static PageRoute<T> mapRoute<T>(Business business) {
    final builder = mapBuilder;
    assert(
      builder != null,
      'BusinessNavigation.configure must run during app bootstrap.',
    );
    return platformRoute<T>(builder!(business));
  }
}
