import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import 'scroll_blur_overlay.dart';

/// Global scaffold that ensures every screen picks up the correct background,
/// status bar style, and safe-area insets.
///
/// Uses a plain Column([header, Expanded(body), footer]) instead of FScaffold
/// to avoid FScaffold's layout bug where the body area gets zero height.
class ScreenScaffold extends StatelessWidget {
  final List<Widget> children;
  final Widget? header;
  final Widget? footer;
  final Color? bodyColor;
  final Color? statusBarColor;
  final Color? bottomSafeAreaColor;
  final bool includeTopSafeArea;
  final bool includeBottomSafeArea;
  final bool enableScrollBlur;

  const ScreenScaffold({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.bodyColor,
    this.statusBarColor,
    this.bottomSafeAreaColor,
    this.includeTopSafeArea = true,
    this.includeBottomSafeArea = true,
    this.enableScrollBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedBodyColor = bodyColor ?? theme.background;
    final hasFooter = footer != null;
    final resolvedStatusBarColor = statusBarColor ?? resolvedBodyColor;
    final resolvedBottomInsetColor = bottomSafeAreaColor ?? resolvedBodyColor;

    final isDark = _brightnessFor(resolvedStatusBarColor) == Brightness.dark;
    final systemOverlayStyle = SystemUiOverlayStyle(
      statusBarColor: resolvedStatusBarColor,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlayStyle,
      child: ColoredBox(
        color: resolvedBodyColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) SafeArea(bottom: false, child: header!),
            Expanded(
              child: SafeArea(
                top: header == null && includeTopSafeArea,
                bottom: includeBottomSafeArea && !hasFooter,
                child: ColoredBox(
                  color: resolvedBodyColor,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                      // Fades scrolling content into the header's bottom
                      // edge instead of letting it cut off hard underneath
                      // it. No-op for screens whose content never reaches
                      // this strip.
                      if (header != null && enableScrollBlur)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: ScrollBlurOverlay(
                            height: AppDimens.gapXL,
                            tintColor: resolvedBodyColor,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasFooter)
              DecoratedBox(
                decoration: BoxDecoration(color: resolvedBottomInsetColor),
                child: SafeArea(
                  top: false,
                  bottom: includeBottomSafeArea,
                  child: footer!,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Brightness _brightnessFor(Color color) =>
      color.computeLuminance() > 0.5 ? Brightness.light : Brightness.dark;
}
