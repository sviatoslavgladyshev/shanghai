import 'package:mvp/data/discovery/demo_businesses.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/discovery/discovery_screens.dart'
    show BusinessDetailScreen, BusinessMapScreen;
import 'package:mvp/features/platform/business_navigation.dart';
import 'package:mvp/features/platform/coupon_ui.dart';
import 'package:mvp/features/platform/platform_screens.dart';
import 'package:mvp/services/theme_mode_service.dart';
import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/widgets/buttons/toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'APP_ENV=dev_preview\n');
    await ThemeModeService.initialize();
    BusinessNavigation.configure(
      detail: (b) => BusinessDetailScreen(business: b),
      map: (b) => BusinessMapScreen(business: b),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeModeService.setMode(AppThemeMode.system);
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.ru);
  });

  Future<void> pumpCoupons(WidgetTester tester, {String? businessName}) async {
    await tester.pumpWidget(
      MyApp(
        home: CouponDiscoveryScreen(
          businessId: kDemoTeaHouseId,
          businessName: businessName ?? kDemoBusinesses.first.name.resolve(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('renders venue coupons without duplicated discount', (
    tester,
  ) async {
    await pumpCoupons(tester);

    expect(find.text('Купоны заведения'), findsOneWidget);
    expect(find.text('Чайный дом Юйюань'), findsWidgets);
    expect(find.textContaining('доступн'), findsOneWidget);
    expect(find.text('−20%'), findsOneWidget);
    expect(find.text('Чайную церемонию'), findsOneWidget);
    expect(find.text('−20% на чайную церемонию'), findsNothing);
    expect(find.textContaining('Действует до'), findsOneWidget);
    expect(find.textContaining('2026-08'), findsNothing);
    expect(find.text('Сохранить купон'), findsOneWidget);
    expect(find.byType(CouponOfferCard), findsOneWidget);
  });

  testWidgets('shows English coupon chrome and offer copy', (tester) async {
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.en);
    await pumpCoupons(tester);

    expect(find.text('Venue coupons'), findsOneWidget);
    expect(find.text('Yuyuan Cloud Tea House'), findsWidgets);
    expect(find.text('Save coupon'), findsOneWidget);
    expect(find.text('Tea ceremony'), findsOneWidget);
    expect(
      find.text('Discount applies when booking the service'),
      findsOneWidget,
    );
    expect(find.textContaining('Valid until'), findsOneWidget);
    expect(find.text('Сохранить купон'), findsNothing);
  });

  testWidgets('saving a coupon shows saved state', (tester) async {
    await pumpCoupons(tester);

    await tester.tap(find.text('Сохранить купон'));
    await tester.pumpAndSettle();

    expect(find.text('Сохранён'), findsOneWidget);
    expect(find.text('Сохранить купон'), findsNothing);
    expect(find.text('Открыть купон'), findsOneWidget);
  });
}
