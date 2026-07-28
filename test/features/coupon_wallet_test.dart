import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_models.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/discovery/discovery_screens.dart'
    show BusinessDetailScreen, BusinessMapScreen;
import 'package:mvp/features/platform/business_navigation.dart';
import 'package:mvp/features/platform/coupon_ui.dart';
import 'package:mvp/features/platform/liquid_platform_ui.dart';
import 'package:mvp/features/platform/messaging_ui.dart';
import 'package:mvp/features/platform/platform_screens.dart';
import 'package:mvp/services/theme_mode_service.dart';
import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/widgets/buttons/toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Future<void> pumpWallet(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(home: CouponWalletScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  /// Detail body is a lazy [ListView]; lower sections sit below the default
  /// 800×600 test surface until scrolled into the cache extent.
  Future<void> openCouponDetails(WidgetTester tester) async {
    await tester.tap(find.byType(CouponWalletCard));
    await tester.pumpAndSettle();
  }

  Future<void> revealDetailSection(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CouponDetailsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wallet shows business identity and discount once', (
    tester,
  ) async {
    await pumpWallet(tester);

    expect(find.text('Мои купоны'), findsOneWidget);
    expect(find.textContaining('активн'), findsOneWidget);
    expect(find.text('Чайный дом Юйюань'), findsWidgets);
    expect(find.text('−20%'), findsOneWidget);
    expect(find.text('Чайную церемонию'), findsOneWidget);
    expect(find.text('−20% на чайную церемонию'), findsNothing);
    expect(find.text('Активен'), findsWidgets);
    expect(find.textContaining('до '), findsWidgets);
    expect(find.byType(CouponWalletCard), findsOneWidget);
    expect(find.byType(ConversationAvatar), findsWidgets);
    expect(find.byType(LiquidGlassStatusBadge), findsWidgets);
  });

  testWidgets('details shows QR actions without sticky Show QR', (
    tester,
  ) async {
    await pumpWallet(tester);
    await openCouponDetails(tester);

    expect(find.text('Детали купона'), findsOneWidget);
    expect(find.text('−20%'), findsWidgets);
    expect(find.text('AT-TEA-20'), findsWidgets);
    expect(find.textContaining('Покажите QR-код'), findsOneWidget);
    expect(find.text('Скопировать код'), findsOneWidget);
    expect(find.text('Увеличить QR'), findsOneWidget);
    expect(find.text('Показать QR-код'), findsNothing);

    await revealDetailSection(tester, find.byType(CouponActionsSection));
    expect(find.byType(CouponActionsSection), findsOneWidget);
    expect(find.text('Действия'), findsOneWidget);
    expect(find.text('Добавить напоминание'), findsOneWidget);
  });

  testWidgets('enlarge QR opens presentation', (tester) async {
    await pumpWallet(tester);
    await openCouponDetails(tester);

    final enlarge = find.text('Увеличить QR');
    await revealDetailSection(tester, enlarge);
    await tester.tap(enlarge);
    await tester.pumpAndSettle();

    expect(find.text('Закрыть'), findsOneWidget);
    expect(find.text('AT-TEA-20'), findsWidgets);
  });

  testWidgets('English locale uses English chrome', (tester) async {
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.en);
    await pumpWallet(tester);

    expect(find.text('My coupons'), findsOneWidget);
    expect(find.text('Active'), findsWidgets);
    expect(find.text('Мои купоны'), findsNothing);
  });

  test('sorts wallet coupons active then used then expired', () {
    final active = CouponSummary(
      id: 'a',
      title: 'A',
      status: 'ACTIVE',
      expiresAt: DateTime.now().add(const Duration(days: 2)),
      claimed: true,
      claimStatus: 'CLAIMED',
      businessName: 'Tea',
      discountPercentage: 10,
    );
    final used = CouponSummary(
      id: 'b',
      title: 'B',
      status: 'ACTIVE',
      expiresAt: DateTime.now().add(const Duration(days: 5)),
      claimed: true,
      claimStatus: 'REDEEMED',
      businessName: 'Tea',
      discountPercentage: 15,
    );
    final expired = CouponSummary(
      id: 'c',
      title: 'C',
      status: 'ACTIVE',
      expiresAt: DateTime.now().subtract(const Duration(days: 1)),
      claimed: true,
      claimStatus: 'CLAIMED',
      businessName: 'Tea',
      discountPercentage: 20,
    );
    final sorted = CouponSummary.sortForWallet([expired, used, active]);
    expect(sorted.map((c) => c.id).toList(), ['a', 'b', 'c']);
  });

  test('redeem QR payload only for saved active coupons', () {
    final saved = CouponSummary(
      id: '50000000-0000-4000-8000-000000000001',
      title: 'Tea',
      status: 'ACTIVE',
      expiresAt: DateTime.now().add(const Duration(days: 3)),
      claimed: true,
      claimStatus: 'CLAIMED',
    );
    final used = saved.copyWith(claimStatus: 'REDEEMED');
    expect(
      saved.redemptionQrPayload('preview-user'),
      'ateno:coupon-claim:50000000-0000-4000-8000-000000000001:preview-user',
    );
    expect(used.redemptionQrPayload('preview-user'), isNull);
  });
}
