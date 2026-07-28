import 'package:flutter/widgets.dart';
import 'app_theme.dart';

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle display = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.15,
    letterSpacing: -0.6,
  );

  static const TextStyle screenTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.5,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  /// Compact title beside [AppBackButton] on pushed screens.
  /// Tab roots still use [screenTitle]; nav bars never should.
  static const TextStyle navTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.3,
  );

  static const TextStyle subheading = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: -0.2,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  static const TextStyle label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
  );

  static const TextStyle button = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static const TextStyle overline = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
  );
}

class AppTypographyData {
  final AppThemeData theme;

  const AppTypographyData(this.theme);

  TextStyle get display =>
      AppTextStyles.display.copyWith(color: theme.textPrimary);
  TextStyle get screenTitle =>
      AppTextStyles.screenTitle.copyWith(color: theme.textPrimary);
  TextStyle get title => AppTextStyles.title.copyWith(color: theme.textPrimary);
  TextStyle get sectionTitle =>
      AppTextStyles.sectionTitle.copyWith(color: theme.textPrimary);
  TextStyle get navTitle =>
      AppTextStyles.navTitle.copyWith(color: theme.textPrimary);
  TextStyle get subheading =>
      AppTextStyles.subheading.copyWith(color: theme.textPrimary);
  TextStyle get body => AppTextStyles.body.copyWith(color: theme.textPrimary);
  TextStyle get caption =>
      AppTextStyles.caption.copyWith(color: theme.textSecondary);
  TextStyle get label => AppTextStyles.label.copyWith(color: theme.textPrimary);
  TextStyle get button =>
      AppTextStyles.button.copyWith(color: theme.background);
  TextStyle get overline =>
      AppTextStyles.overline.copyWith(color: theme.textSecondary);
}

extension AppThemeTypography on AppThemeData {
  AppTypographyData get text => AppTypographyData(this);
}

extension AppTypographyContext on BuildContext {
  AppTypographyData get appText => appTheme.text;
}
