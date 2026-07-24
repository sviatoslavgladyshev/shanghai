import 'package:flutter/foundation.dart' show kReleaseMode;

import '../core/config/app_environment.dart';
import '../ui/widgets/buttons/toggle.dart' show AppThemeMode;

// ┌──────────────────────────────────────────────────────────┐
// │  DEV PREVIEW — set the screen name below to jump        │
// │  straight to it on hot-restart with mock data.          │
// │                                                         │
// │  Set to null (or empty) to run the normal app flow.     │
// └──────────────────────────────────────────────────────────┘

/// Change this to the screen you want to preview.
///
/// Examples:
///   'furniture_detail_screen'
///   'design_result_screen'
///   'all_designs_screen'
///   'scan_flow_screen'
///   'profile_screen'
///   'settings_screen'
///   'edit_profile_screen'
///   'usage_limit_detail_screen'
///   'main_host'
///   'tabs_view'
///   'home_screen'
///   'home_tracking_widget'
///   'home_tracking_3d_widget'
///   'home_tracking_failed_widget'
///   'privacy_policy_screen'
///   'terms_of_service_screen'
///   'sign_in_screen'
///   'loading_scene'
///   'live_activity_preview'
///
/// Set to null to disable and run the normal app.
const bool _enableDevPreview = false;

/// Safety net: release builds (`flutter build ios/appbundle --release`, which
/// is what produces a store upload) always run the normal app flow, even if
/// [_enableDevPreview] was accidentally left on. No need to remember to flip
/// the flag before shipping — only debug/profile runs ever see dev preview.
final bool _devPreviewActive =
    _enableDevPreview && AppEnvironmentConfig.allowsMockData && !kReleaseMode;

String? get devPreviewScreen => _devPreviewActive ? 'scan_flow_screen' : null;

/// When true, [CameraView] skips the camera permission prompt and goes straight
/// to mock capture mode. Enable when running on iOS Simulator where the real
/// camera is unavailable.
bool get devPreviewSkipCamera => _devPreviewActive;

/// Dev-preview only: when previewing 'post_signup_onboarding_flow_screen',
/// jumps straight to this phase with mock answers instead of restoring real
/// progress. Must match a phase name from the flow's internal `_Phase` enum:
///   'welcomeIntro' | 'intro' | 'scan' | 'questionnaire' | 'socialProof' |
///   'comparison' | 'processing' | 'welcome'
/// Set to null to restore real progress as usual.
String? get devPreviewOnboardingPhase => _devPreviewActive ? 'intro' : null;

/// Dev-preview only: when [devPreviewOnboardingPhase] is 'questionnaire',
/// picks which question (0-based, 0-9) to land on.
const int devPreviewOnboardingQuestionStep = 0;

/// Dev-preview only: forces the app's light/dark appearance while previewing,
/// overriding the user's saved theme preference and the platform brightness.
/// Set to null to use the real theme mode instead.
const AppThemeMode? devPreviewThemeMode = null;
