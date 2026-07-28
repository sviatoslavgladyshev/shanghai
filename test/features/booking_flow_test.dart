import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/dev_preview_platform_data.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/platform/booking_flow_screen.dart';
import 'package:mvp/features/platform/booking_flow_ui.dart';
import 'package:mvp/features/platform/booking_ui.dart';
import 'package:mvp/services/theme_mode_service.dart';
import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/widgets/buttons/toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'APP_ENV=dev_preview\n');
    await ThemeModeService.initialize();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeModeService.setMode(AppThemeMode.system);
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.ru);
  });

  group('BookingPresentation booking-flow helpers', () {
    test('short weekday and month are localized', () {
      final day = DateTime(2026, 7, 29);
      expect(BookingPresentation.shortWeekday(day), 'Ср');
      expect(BookingPresentation.shortMonth(day), 'июл.');
    });

    test('detects after-midnight calendar day', () {
      final selected = DateTime(2026, 7, 29);
      final late = DateTime(2026, 7, 30, 2, 0);
      final same = DateTime(2026, 7, 29, 18, 0);
      expect(BookingPresentation.isNextCalendarDay(selected, late), isTrue);
      expect(BookingPresentation.isNextCalendarDay(selected, same), isFalse);
    });

    test('strips shared location venue prefix', () {
      final parts = BookingPresentation.locationDisplayLabels([
        'Юйюань · Главный зал',
        'Юйюань · Сад',
      ]);
      expect(parts.context, 'Юйюань');
      expect(parts.labels, ['Главный зал', 'Сад']);
    });

    test('formats Russian guest pluralization', () {
      expect(BookingPresentation.formatGuests(1), '1 гость');
      expect(BookingPresentation.formatGuests(2), '2 гостя');
      expect(BookingPresentation.formatGuests(5), '5 гостей');
    });
  });

  group('BookingFlowScreen', () {
    Future<void> pumpFlow(WidgetTester tester) async {
      await tester.pumpWidget(
        const MyApp(
          home: BookingFlowScreen(
            businessId: kPreviewBusinessId,
            businessName: 'Чайный дом Юйюань',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }

    testWidgets('renders guided sections without Material chips', (
      tester,
    ) async {
      await pumpFlow(tester);

      expect(find.text('Бронирование'), findsOneWidget);
      expect(find.text('Чайный дом Юйюань'), findsOneWidget);
      expect(find.text('Выберите детали посещения'), findsOneWidget);
      expect(find.text('Услуга'), findsOneWidget);
      expect(find.text('Локация'), findsOneWidget);
      expect(find.text('Главный зал'), findsWidgets);
      expect(find.text('Сад'), findsOneWidget);
      expect(find.text('Юйюань · Главный зал'), findsNothing);
      expect(find.byType(LiquidSegmentedSelector), findsWidgets);
      expect(find.byType(BookingDateStrip), findsOneWidget);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Количество гостей'),
        120,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.byType(GuestStepper), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Подтвердить бронирование'),
        120,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Доступное время'), findsOneWidget);
      expect(find.text('Ваше бронирование'), findsOneWidget);
      expect(find.byType(BookingConfirmationFooter), findsOneWidget);
    });

    testWidgets('guest stepper increments and decrements', (tester) async {
      await pumpFlow(tester);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byType(GuestStepper),
        120,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      final increase = find.bySemanticsLabel('Увеличить число гостей');
      final decrease = find.bySemanticsLabel('Уменьшить число гостей');
      expect(increase, findsOneWidget);

      await tester.tap(increase);
      await tester.pumpAndSettle();
      expect(find.text('2 гостя'), findsWidgets);

      await tester.tap(decrease);
      await tester.pumpAndSettle();
      expect(find.text('1 гость'), findsWidgets);
    });

    testWidgets('switching service updates summary', (tester) async {
      await pumpFlow(tester);

      expect(find.text('Чайная церемония'), findsWidgets);
      await tester.tap(find.text('Столик в чайном доме'));
      await tester.pumpAndSettle();
      expect(find.text('Столик в чайном доме'), findsWidgets);
    });
  });
}
