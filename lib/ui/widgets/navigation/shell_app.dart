import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../misc/screen_scaffold.dart';
import '../misc/scroll_blur_overlay.dart';

/// Root shell that wraps every main screen.
///
/// Delegates to [ScreenScaffold] so every screen gets white safe-area
/// insets that match the header and bottom nav.
class AppShell extends StatelessWidget {
  final Widget body;
  final Widget? header;
  final Widget? bottomNav;
  final Color? bodyColor;

  const AppShell({
    super.key,
    required this.body,
    this.header,
    this.bottomNav,
    this.bodyColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return ScreenScaffold(
      bodyColor: bodyColor,
      header: header,
      statusBarColor: bottomNav == null
          ? null
          : (bodyColor ?? theme.background).withValues(alpha: 0),
      bottomSafeAreaColor: bodyColor ?? theme.background,
      includeTopSafeArea: bottomNav == null,
      includeBottomSafeArea: bottomNav == null,
      children: [
        Expanded(
          child: bottomNav == null
              ? body
              : Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    body,
                    // Tabs with no header of their own (e.g. Home) let
                    // content scroll under the raw status bar; this fades it
                    // into a blur there instead of a hard cut. Tabs with a
                    // header get the equivalent treatment from
                    // [ScreenScaffold] itself.
                    if (header == null)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: ScrollBlurOverlay(
                          height: (MediaQuery.viewPaddingOf(context).top * 0.82)
                              .clamp(0.0, 48.0)
                              .toDouble(),
                          tintColor: bodyColor ?? theme.background,
                          sigma: 8,
                          maxTintOpacity: 0.48,
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: SizedBox(
                        height: AppDimens.bottomNavHeight,
                        child: bottomNav!,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
