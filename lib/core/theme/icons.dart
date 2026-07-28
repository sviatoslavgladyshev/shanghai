import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import 'colors.dart';

class AppIcons {
  AppIcons._();

  static Widget circle({Color color = AppColors.primary, double size = 24.0}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  static Widget square({Color color = AppColors.primary, double size = 24.0}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  static Widget bar({
    Color color = AppColors.primary,
    double width = 20.0,
    double height = 4.0,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  static Widget home({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedHome01,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget person({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedUser,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget cube3d({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedCube,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget heart({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedFavourite,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget trips({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedRoute01,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget designs({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedGridView,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget map({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedMaps,
      size: size,
      color: color ?? AppColors.primary,
    );
  }

  static Widget search({Color? color, double size = 24.0}) {
    return HugeIcon(
      icon: HugeIcons.strokeRoundedSearch01,
      size: size,
      color: color ?? AppColors.primary,
    );
  }
}
