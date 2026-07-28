import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../core/config/app_environment.dart';
import '../../ui/widgets/misc/slide_route.dart';

PageRoute<T> platformRoute<T>(Widget page) => SlideRoute<T>(page: page);

Future<String?> currentUserSub() async {
  final token = await CognitoAuthService.instance.accessToken();
  if (token != null) {
    final parts = token.split('.');
    if (parts.length >= 2) {
      try {
        final normalized = base64Url.normalize(parts[1]);
        final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
        if (payload is Map && payload['sub'] != null) {
          return payload['sub'].toString();
        }
      } catch (_) {}
    }
  }
  return AppEnvironmentConfig.allowsMockData ? 'preview-user' : null;
}
