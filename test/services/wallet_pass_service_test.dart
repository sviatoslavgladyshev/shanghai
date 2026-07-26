import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mvp/services/wallet_pass_service.dart';

void main() {
  test('Google Wallet stays disabled until credentials are provided', () {
    expect(WalletPassService.isGoogleWalletEnabled, isFalse);
  });

  test('Apple Wallet platform gate follows TargetPlatform', () {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    expect(WalletPassService.isAppleWalletPlatform, isIos);
  });
}
