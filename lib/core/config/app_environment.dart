import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum AppEnvironment { devPreview, production }

class AppEnvironmentConfig {
  AppEnvironmentConfig._();

  static const String _compileTimeRaw = String.fromEnvironment(
    'APP_ENV',
    defaultValue: '',
  );

  /// Prefer root `.env` `APP_ENV`, then `--dart-define=APP_ENV=...`, then
  /// production.
  static String get _raw {
    final fromDotenv = (dotenv.isInitialized
            ? (dotenv.env['APP_ENV'] ?? '')
            : '')
        .trim();
    if (fromDotenv.isNotEmpty) return fromDotenv;
    if (_compileTimeRaw.trim().isNotEmpty) return _compileTimeRaw.trim();
    return 'production';
  }

  static AppEnvironment get current {
    switch (_raw.toLowerCase()) {
      case 'dev_preview':
      case 'dev-preview':
        if (kReleaseMode) {
          throw StateError(
            'APP_ENV=dev_preview is forbidden in release builds.',
          );
        }
        return AppEnvironment.devPreview;
      case 'production':
      case 'prod':
        return AppEnvironment.production;
      case 'dev':
        // Legacy label used in early .env files — treat as production API
        // mode (no demo listings). Use APP_ENV=dev_preview for mock data.
        return AppEnvironment.production;
      default:
        throw StateError(
          'Unsupported APP_ENV="$_raw". Use production or dev_preview.',
        );
    }
  }

  static bool get allowsMockData => current == AppEnvironment.devPreview;

  static bool get isProduction => current == AppEnvironment.production;

  static void validate() {
    current;
  }
}
