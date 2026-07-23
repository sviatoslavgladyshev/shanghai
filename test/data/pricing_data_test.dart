import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/pricing_data.dart';

void main() {
  group('storeProductIdForSubscriptionPlan', () {
    test('maps backend annual plan names', () {
      expect(
        storeProductIdForSubscriptionPlan('pro_annual'),
        'ateno_pro_annual',
      );
    });

    test('maps the backend default Pro plan to monthly', () {
      expect(storeProductIdForSubscriptionPlan('pro'), 'ateno_pro_monthly');
    });

    test('keeps Google Play and App Store product IDs unchanged', () {
      expect(
        storeProductIdForSubscriptionPlan('ateno_pro_monthly'),
        'ateno_pro_monthly',
      );
    });
  });
}
