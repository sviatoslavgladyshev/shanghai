import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Color, PaintingBinding, debugPrint;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../firebase_options.dart';
import '../../services/firebase_app_check_service.dart';
import '../../services/theme_mode_service.dart';

Future<void> bootstrapApp() async {
  PaintingBinding.instance.imageCache.maximumSize = 300;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 120 * 1024 * 1024;

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await _configureFirebaseAuthLocale();
  unawaited(FirebaseAppCheckService.activate());
  await ThemeModeService.initialize();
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

Future<void> _configureFirebaseAuthLocale() async {
  if (kIsWeb) return;
  try {
    await FirebaseAuth.instance.setLanguageCode('ru');
  } catch (e) {
    debugPrint('[main] Firebase Auth locale setup skipped: $e');
  }
}
