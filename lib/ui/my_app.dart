import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/auth/auth_gate.dart';
import '../core/theme/theme.dart';
import '../l10n/app_strings.dart';
import '../services/theme_mode_service.dart';
import 'screens/shared/main_host.dart';
import 'widgets/buttons/toggle.dart' show AppThemeMode;

/// Root of the China discovery product.
///
/// The former room-design launch listeners, generation recovery routes,
/// onboarding previews, and paywall routing deliberately do not live here:
/// only discovery screens are part of the executable application.
class MyApp extends StatelessWidget {
  const MyApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: AppColors.background,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        AppStringsDelegate(),
        FLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (_, _, _) =>
            home ?? const AuthGate(authenticatedHome: MainHost()),
      ),
      builder: (context, child) {
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        return ValueListenableBuilder<AppThemeMode>(
          valueListenable: ThemeModeService.modeListenable,
          builder: (context, mode, _) {
            final brightness = switch (mode) {
              AppThemeMode.light => Brightness.light,
              AppThemeMode.dark => Brightness.dark,
              AppThemeMode.system => platformBrightness,
            };
            final theme = AppThemeData.fromBrightness(brightness);
            final foruiTheme = brightness == Brightness.dark
                ? FThemes.neutral.dark.touch
                : FThemes.neutral.light.touch;
            return LiquidGlassWidgets.wrap(
              theme: GlassThemeData.simple(quality: GlassQuality.standard),
              adaptiveQuality: true,
              child: AppThemeScope(
                data: theme,
                child: FTheme(
                  data: foruiTheme,
                  child: ScrollConfiguration(
                    behavior: const AppScrollBehavior(),
                    child: ColoredBox(
                      color: theme.background,
                      child: DefaultTextStyle(
                        style: theme.text.body,
                        child: IconTheme(
                          data: IconThemeData(color: theme.textPrimary),
                          child: child ?? const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
