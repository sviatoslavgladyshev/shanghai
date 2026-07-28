import 'package:flutter/foundation.dart' show kReleaseMode;

import '../core/config/app_environment.dart';
import '../ui/widgets/buttons/toggle.dart' show AppThemeMode;

// ┌──────────────────────────────────────────────────────────┐
// │  DEV PREVIEW — set the screen name below to jump        │
// │  straight to it on hot-restart with mock data.          │
// │                                                         │
// │  Requires root `.env` → APP_ENV=dev_preview             │
// │  Set to null (or empty) to run the normal app flow.     │
// └──────────────────────────────────────────────────────────┘

/// Flip to `true` for UI-only work (debug/profile + APP_ENV=dev_preview).
const bool _enableDevPreview = false;

/// Safety net: release builds always run the normal app flow, even if
/// [_enableDevPreview] was accidentally left on.
final bool _devPreviewActive =
    _enableDevPreview && AppEnvironmentConfig.allowsMockData && !kReleaseMode;

/// Change this to the screen you want to preview.
///
/// Examples:
///   'auth' / 'sign_in' / 'sign_up'
///   'main_host'
///   'discovery_home'
///   'places'
///   'business_detail'
///   'map'
///   'trips'
///   'profile'
///   'bookings'
///   'booking_detail'
///   'booking_flow'
///   'coupons'
///   'coupon_wallet'
///   'messages'
///   'conversation'
///   'notifications'
///   'settings'
///   'platform_hub'
///
/// Set [_enableDevPreview] to false (or leave APP_ENV=production) for normal flow.
String? get devPreviewScreen => _devPreviewActive ? 'coupon_wallet' : null;

/// Dev-preview only: forces light/dark while previewing.
/// Set to null to use the real theme mode instead.
const AppThemeMode? devPreviewThemeMode = null;
