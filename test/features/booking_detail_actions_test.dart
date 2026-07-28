import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/platform/booking_detail_ui.dart';
import 'package:mvp/l10n/app_strings.dart';
import 'package:mvp/services/booking_calendar.dart';
import 'package:mvp/services/theme_mode_service.dart';
import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/widgets/buttons/toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpMenuOpen(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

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

  testWidgets('QR card exposes only Copy and Save', (tester) async {
    var copied = false;
    var saved = false;
    await tester.pumpWidget(
      MyApp(
        home: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Center(
            child: BookingQRCard(
              qrPayload: 'ateno:booking:AT-TEST',
              confirmationCode: 'AT-TEST',
              onCopy: () => copied = true,
              onSaveImage: (_) => saved = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final strings = AppStrings.ru;
    expect(find.text(strings.bookingQuickActions), findsNothing);
    expect(find.text(strings.bookingShare), findsNothing);
    expect(find.text(strings.bookingCopyCode), findsOneWidget);
    expect(find.text(strings.bookingSaveImage), findsOneWidget);

    await tester.tap(find.text(strings.bookingCopyCode));
    await tester.pump();
    expect(copied, isTrue);

    await tester.tap(find.text(strings.bookingSaveImage));
    await tester.pump();
    expect(saved, isTrue);
  });

  testWidgets('sticky footer shows Wallet, Calendar, Share only', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MyApp(
        home: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: BookingStickyFooter(
              walletAvailable: true,
              onWallet: () => calls.add('wallet'),
              onCalendar: (_) => calls.add('calendar'),
              onShare: (_) => calls.add('share'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final strings = AppStrings.ru;
    expect(find.text(strings.bookingFooterWallet), findsOneWidget);
    expect(
      find.bySemanticsLabel(strings.bookingFooterCalendar),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(strings.bookingFooterShare), findsOneWidget);
    expect(find.text(strings.bookingQuickActions), findsNothing);
    expect(find.text(strings.bookingMenuAppleCalendar), findsNothing);
    expect(find.text(strings.bookingMenuGoogleCalendar), findsNothing);

    await tester.tap(find.text(strings.bookingFooterWallet));
    await tester.tap(find.bySemanticsLabel(strings.bookingFooterCalendar));
    await tester.tap(find.bySemanticsLabel(strings.bookingFooterShare));
    await tester.pump();
    expect(calls, ['wallet', 'calendar', 'share']);
  });

  testWidgets('calendar submenu includes Apple, Google, Outlook', (
    tester,
  ) async {
    BookingCalendarChoice? choice;
    await tester.pumpWidget(
      MyApp(
        home: Builder(
          builder: (context) {
            return ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Center(
                child: GestureDetector(
                  onTap: () async {
                    choice = await showBookingCalendarMenu(
                      context,
                      anchor: const Rect.fromLTWH(120, 400, 52, 52),
                    );
                  },
                  child: const Text('open-calendar'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open-calendar'));
    await _pumpMenuOpen(tester);

    final strings = AppStrings.ru;
    expect(
      find.text(strings.bookingChooseCalendar.toUpperCase()),
      findsOneWidget,
    );
    expect(find.text(strings.bookingMenuAppleCalendar), findsOneWidget);
    expect(find.text(strings.bookingMenuGoogleCalendar), findsOneWidget);
    expect(find.text(strings.bookingMenuOutlook), findsOneWidget);

    final appleEnabled = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (appleEnabled) {
      await tester.tap(find.text(strings.bookingMenuAppleCalendar));
    } else {
      expect(
        find.text(strings.bookingAppleCalendarUnavailable),
        findsOneWidget,
      );
      await tester.tap(find.text(strings.bookingMenuGoogleCalendar));
    }
    await _pumpMenuOpen(tester);
    expect(
      choice,
      appleEnabled ? BookingCalendarChoice.apple : BookingCalendarChoice.google,
    );
  });

  testWidgets('overflow is short and opens manage sheet', (tester) async {
    BookingOverflowAction? overflow;
    BookingManageAction? manage;
    await tester.pumpWidget(
      MyApp(
        home: Builder(
          builder: (context) {
            return ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        overflow = await showBookingOverflowMenu(
                          context,
                          anchor: const Offset(200, 120),
                          canManage: true,
                        );
                      },
                      child: const Text('open-overflow'),
                    ),
                    GestureDetector(
                      onTap: () async {
                        manage = await showBookingManageSheet(context);
                      },
                      child: const Text('open-manage'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final strings = AppStrings.ru;
    await tester.tap(find.text('open-overflow'));
    await _pumpMenuOpen(tester);

    expect(find.text(strings.bookingRefresh), findsOneWidget);
    expect(find.text(strings.bookingCopyBookingNumber), findsOneWidget);
    expect(find.text(strings.bookingSaveQr), findsOneWidget);
    expect(find.text(strings.bookingManageMenu), findsOneWidget);
    expect(find.text(strings.bookingShare), findsNothing);
    expect(find.text(strings.bookingMenuGoogleCalendar), findsNothing);
    expect(find.text(strings.bookingMenuOutlook), findsNothing);
    expect(find.text(strings.bookingReschedule), findsNothing);
    expect(find.text(strings.bookingCancel), findsNothing);

    await tester.tap(find.text(strings.bookingManageMenu));
    await _pumpMenuOpen(tester);
    expect(overflow, BookingOverflowAction.manage);

    await tester.tap(find.text('open-manage'));
    await tester.pumpAndSettle();
    expect(find.text(strings.bookingManageTitle), findsOneWidget);
    expect(find.text(strings.bookingReschedule), findsOneWidget);
    expect(find.text(strings.bookingWaitlist), findsOneWidget);
    expect(find.text(strings.bookingCancel), findsOneWidget);

    await tester.tap(find.text(strings.bookingCancel));
    await tester.pumpAndSettle();
    expect(manage, BookingManageAction.cancel);
  });

  testWidgets('completed bookings hide manage entry', (tester) async {
    await tester.pumpWidget(
      MyApp(
        home: Builder(
          builder: (context) {
            return ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Center(
                child: GestureDetector(
                  onTap: () => showBookingOverflowMenu(
                    context,
                    anchor: const Offset(200, 120),
                    canManage: false,
                  ),
                  child: const Text('open-overflow'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open-overflow'));
    await _pumpMenuOpen(tester);

    final strings = AppStrings.ru;
    expect(find.text(strings.bookingManageMenu), findsNothing);
    expect(find.text(strings.bookingRefresh), findsOneWidget);
    expect(find.text(strings.bookingCopyBookingNumber), findsOneWidget);
    expect(find.text(strings.bookingSaveQr), findsOneWidget);
  });

  testWidgets('footer scroll padding clears safe area and message', (
    tester,
  ) async {
    late double padding;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(bottom: 34)),
        child: Builder(
          builder: (context) {
            padding = BookingStickyFooter.scrollBottomPadding(
              context,
              hasMessage: true,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(padding, greaterThan(34 + 52));
  });
}
