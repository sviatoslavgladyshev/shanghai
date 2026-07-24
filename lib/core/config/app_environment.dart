import 'package:flutter/foundation.dart';

enum AppEnvironment { devPreview, production }

class AppEnvironmentConfig {
  AppEnvironmentConfig._();

  static const String _raw = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static AppEnvironment get current {
    switch (_raw.trim().toLowerCase()) {
      case 'dev_preview':
        if (kReleaseMode) {
          throw StateError(
            'APP_ENV=dev_preview is forbidden in release builds.',
          );
        }
        return AppEnvironment.devPreview;
      case 'production':
        return AppEnvironment.production;
      default:
        throw StateError(
          'Unsupported APP_ENV="$_raw". Use dev_preview or production.',
        );
    }
  }

  static bool get allowsMockData => current == AppEnvironment.devPreview;

  static void validate() {
    current;
  }
}
