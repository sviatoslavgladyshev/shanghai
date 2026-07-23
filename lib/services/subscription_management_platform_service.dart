import 'package:flutter/services.dart';

class SubscriptionManagementPlatformService {
  SubscriptionManagementPlatformService._();

  static const MethodChannel _channel = MethodChannel(
    'com.ateno/subscription_management',
  );

  static Future<void> openManageSubscriptions({String? productId}) {
    return _channel.invokeMethod<void>('openManageSubscriptions', {
      if (productId != null && productId.trim().isNotEmpty)
        'productId': productId.trim(),
    });
  }
}
