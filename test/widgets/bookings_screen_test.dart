import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_models.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/discovery/discovery_screens.dart'
    show BusinessDetailScreen, BusinessMapScreen;
import 'package:mvp/features/platform/booking_ui.dart';
import 'package:mvp/features/platform/business_navigation.dart';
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

  group('BookingPresentation', () {
    test('formats Russian date and time', () {
      final at = DateTime(2026, 7, 30, 18, 30);
      expect(BookingPresentation.formatDate(at), '30 июля 2026');
      expect(BookingPresentation.formatTime(at), '18:30');
    });

    test('formats guests', () {
      expect(BookingPresentation.formatGuests(1), '1 гость');
      expect(BookingPresentation.formatGuests(2), '2 гостя');
      expect(BookingPresentation.formatGuests(5), '5 гостей');
    });

    test('formats price without decimals for whole amounts', () {
      expect(BookingPresentation.formatPrice(33600, 'CNY'), '336 CNY');
      expect(BookingPresentation.formatPrice(0, 'CNY'), 'Бесплатно');
    });

    test('localizes status labels', () {
      expect(BookingPresentation.statusLabel('CONFIRMED'), 'Подтверждено');
      expect(BookingPresentation.statusLabel('COMPLETED'), 'Завершено');
      expect(BookingPresentation.statusLabel('PENDING'), 'Ожидает');
      expect(
        BookingPresentation.statusLabel('CANCELLED_BY_CUSTOMER'),
        'Отменено',
      );
    });
  });

  group('MyBookingsScreen', () {
    testWidgets('shows business-first booking passes', (tester) async {
      await tester.pumpWidget(const MyApp(home: MyBookingsScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.text('Бронирования'), findsOneWidget);
      expect(find.text('Чайный дом Юйюань'), findsWidgets);
      expect(find.textContaining('Бронь №AT-DEMO001'), findsOneWidget);
      expect(find.text('Подтверждено'), findsOneWidget);
      expect(find.text('Бесплатно'), findsNothing);
      expect(find.text('336 CNY'), findsNothing);
      expect(find.text('Завершено'), findsOneWidget);

      final scrollable = find.byType(Scrollable).first;
      final pending = find.text('Ожидает');
      await tester.scrollUntilVisible(pending, 160, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(pending, findsOneWidget);

      final cancelled = find.text('Отменено');
      await tester.scrollUntilVisible(cancelled, 160, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(cancelled, findsOneWidget);

      // Raw timestamp must not appear as primary content.
      expect(find.textContaining('06:30:34'), findsNothing);
    });

    testWidgets('small iPhone does not overflow', (tester) async {
      // Logical 320×568 (classic SE) → physical = size × DPR.
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp(home: MyBookingsScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  });

  group('BookingSummary parsing', () {
    test('reads business fields', () {
      final summary = BookingSummary.fromJson({
        'id': '1',
        'status': 'CONFIRMED',
        'confirmation_code': 'AT-1',
        'timezone': 'Asia/Shanghai',
        'starts_at': '2026-07-30T10:30:00.000Z',
        'party_size': 2,
        'total_minor': '1000',
        'discount_minor': '0',
        'currency': 'CNY',
        'business_id': 'b1',
        'business_name': 'Tea House',
      });
      expect(summary.businessName, 'Tea House');
      expect(summary.businessId, 'b1');
    });
  });
}
