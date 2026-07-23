import 'package:flutter/widgets.dart';

class AppMotion {
  AppMotion._();

  static const Duration micro = Duration(milliseconds: 80);
  static const Duration tap = Duration(milliseconds: 100);
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration quick = Duration(milliseconds: 150);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration overlay = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration hero = Duration(milliseconds: 560);
  static const Duration heroSlow = Duration(milliseconds: 950);

  static const Curve emphasize = Curves.easeOutCubic;
  static const Curve standard = Curves.easeOutQuart;
  static const Curve settle = Curves.easeInOutCubic;
  static const Curve exit = Curves.easeInCubic;

  static const double enterOffsetY = 18.0;
  static const double enterScale = 0.985;
  static const double overlayScale = 0.97;
  static const int staggerMs = 36;
}
