import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mvp/services/wallet_pass_service.dart';

void main() {
  test(
    'Google Wallet UI follows Android platform; credentials gate at API',
    () {
      // Widget tests default to Android. The Android chrome still offers Google
      // Wallet; issuer credentials are enforced when add/status is called.
      final onAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      expect(WalletPassService.isGoogleWalletPlatform, onAndroid);
      expect(WalletPassService.isGoogleWalletEnabled, onAndroid);
    },
  );

  test('Apple Wallet platform gate follows TargetPlatform', () {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    expect(WalletPassService.isAppleWalletPlatform, isIos);
  });
}
