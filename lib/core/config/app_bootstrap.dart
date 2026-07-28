import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Color, PaintingBinding;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../data/discovery/discovery_repository.dart';
import '../../features/discovery/discovery_screens.dart'
    show BusinessDetailScreen, BusinessMapScreen;
import '../../features/platform/business_navigation.dart';
import '../../services/push_notification_service.dart';
import '../../services/theme_mode_service.dart';
import 'api_config.dart';
import 'app_environment.dart';

Future<void> bootstrapApp() async {
  AppEnvironmentConfig.validate();
  // Resolve this during bootstrap so production fails before rendering when
  // its real AWS API URL was not supplied.
  ApiConfig.baseUrl;
  PaintingBinding.instance.imageCache.maximumSize = 300;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 120 * 1024 * 1024;

  BusinessNavigation.configure(
    detail: (b) => BusinessDetailScreen(business: b),
    map: (b) => BusinessMapScreen(business: b),
  );

  await ThemeModeService.initialize();
  await PushNotificationService.instance.initialize();
  // Load live business directory so place cards share IDs with bookings/coupons/messages.
  unawaited(DiscoveryRepositories.current.ensureLoaded());
  // Pre-warm the shared glass navigation treatment before the discovery
  // shell is shown.
  unawaited(LiquidGlassWidgets.initialize());

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
}
