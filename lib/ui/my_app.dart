import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:forui/forui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../config/dev_preview.dart';
import '../config/dev_preview_registry.dart';
import '../core/auth/auth_gate.dart';
import '../core/theme/theme.dart';
import '../features/discovery/app_language.dart';
import '../features/discovery/discovery_preferences.dart';
import '../l10n/app_strings.dart';
import '../services/theme_mode_service.dart';
import 'screens/shared/main_host.dart';
import 'widgets/buttons/toggle.dart' show AppThemeMode;

/// Root of the China discovery product.
///
/// The former room-design launch listeners, generation recovery routes,
/// onboarding previews, and paywall routing deliberately do not live here:
/// only discovery screens are part of the executable application.
class MyApp extends StatefulWidget {
  const MyApp({super.key, this.home});

  final Widget? home;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    DiscoveryPreferences.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.home == null && (devPreviewScreen?.isNotEmpty ?? false)) {
      final preview = buildDevPreview(devPreviewScreen!);
      if (preview != null) {
        return AnimatedBuilder(
          animation: DiscoveryPreferences.instance,
          builder: (context, _) => _buildApp(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => DevPreviewHost(child: preview),
            ),
            forcedThemeMode: devPreviewThemeMode,
            locale: DiscoveryPreferences.instance.language.locale,
          ),
        );
      }
    }

    return AnimatedBuilder(
      animation: DiscoveryPreferences.instance,
      builder: (context, _) => _buildApp(
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) =>
              widget.home ?? const AuthGate(authenticatedHome: MainHost()),
        ),
        locale: DiscoveryPreferences.instance.language.locale,
      ),
    );
  }

  WidgetsApp _buildApp({
    required RouteFactory onGenerateRoute,
    required Locale locale,
    AppThemeMode? forcedThemeMode,
  }) {
    return WidgetsApp(
      color: AppColors.background,
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLanguage.supportedLocales,
      localeResolutionCallback: (deviceLocale, supported) {
        for (final supportedLocale in supported) {
          if (supportedLocale.languageCode == locale.languageCode) {
            return locale;
          }
        }
        return locale;
      },
      localizationsDelegates: const [
        AppStringsDelegate(),
        FLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      onGenerateRoute: onGenerateRoute,
      builder: (context, child) {
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        return ValueListenableBuilder<AppThemeMode>(
          valueListenable: ThemeModeService.modeListenable,
          builder: (context, mode, _) {
            final effectiveMode = forcedThemeMode ?? mode;
            final brightness = switch (effectiveMode) {
              AppThemeMode.light => Brightness.light,
              AppThemeMode.dark => Brightness.dark,
              AppThemeMode.system => platformBrightness,
            };
            final theme = AppThemeData.fromBrightness(brightness);
            final foruiTheme = brightness == Brightness.dark
                ? FThemes.neutral.dark.touch
                : FThemes.neutral.light.touch;
            return LiquidGlassWidgets.wrap(
              theme: GlassThemeData(
                light: GlassThemeVariant.light.copyWith(
                  quality: GlassQuality.standard,
                  settings: const GlassThemeSettings(
                    glassColor: Color(0xE8FFFFFF),
                    refractiveIndex: 1.06,
                    chromaticAberration: 0,
                    saturation: 1.0,
                    lightIntensity: 1.1,
                    ambientStrength: 0.12,
                    blur: 8,
                    thickness: 12,
                  ),
                ),
                dark: GlassThemeVariant.dark.copyWith(
                  quality: GlassQuality.standard,
                ),
              ),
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
