import 'package:flutter/widgets.dart';
// SELF-IMPORT REMOVED: import '../core/theme/dimens.dart';

class AppDimens {
  AppDimens._();

  // general gaps
  static const double gapXS = 4.0;
  static const double gapS = 8.0;
  static const double gapM = 16.0;
  static const double gapL = 24.0;
  static const double gapXL = 32.0;

  // component-specific spacing
  static const double backButtonSpacing = 12.0;

  // border radii
  static const double radiusXS = 4.0;
  static const double radiusS = 8.0;
  static const double radiusM = 12.0;
  static const double radiusL = 16.0;
  static const double radiusXL = 20.0;
  static const double radiusFull = 999.0;
  static const double buttonRadius = 14.0;
  static const double cardRadius = 12.0;
  static const double inputRadius = 10.0;
  static const double imageRadius = 10.0;

  // control sizing
  static const double iconSizeS = 16.0;
  static const double iconSizeM = 18.0;
  static const double iconSizeL = 20.0;
  static const double iconButtonSize = 32.0;
  static const double buttonHeight = 44.0;
  static const double sheetHandleWidth = 36.0;
  static const double sheetHandleHeight = 4.0;

  // header/footer heights
  static const double headerHeight = 56.0;
  static const double bottomNavHeight = 108.0;

  // layout widths
  static const double compactContentMaxWidth = 560.0;
  static const double contentMaxWidth = 720.0;
  static const double dialogMaxWidth = 360.0;

  // paddings
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: gapM,
    vertical: gapM,
  );
  static const EdgeInsets sectionPadding = EdgeInsets.symmetric(vertical: gapM);
}
