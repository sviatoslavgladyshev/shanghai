import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/features/platform/liquid_platform_ui.dart';
import 'package:mvp/l10n/app_strings.dart';
import 'package:mvp/ui/widgets/navigation/nav_bottom.dart';

Widget _wrap(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

void main() {
  testWidgets('bottom nav hides trips badge at zero unread', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CustomBottomNav(
          currentIndex: 2,
          onTap: (_) {},
          labels: const ['Главная', 'Места', 'Поездки', 'Профиль'],
          badgeCounts: const [0, 0, 0, 0],
        ),
      ),
    );

    expect(find.text('99+'), findsNothing);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('bottom nav shows trips unread count', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CustomBottomNav(
          currentIndex: 2,
          onTap: (_) {},
          labels: const ['Главная', 'Места', 'Поездки', 'Профиль'],
          badgeCounts: const [0, 0, 7, 0],
        ),
      ),
    );

    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('bottom nav shows 99+ for large unread counts', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CustomBottomNav(
          currentIndex: 2,
          onTap: (_) {},
          labels: const ['Главная', 'Места', 'Поездки', 'Профиль'],
          badgeCounts: const [0, 0, 120, 0],
        ),
      ),
    );

    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('LiquidGlassUnreadBadge hides at zero', (tester) async {
    await tester.pumpWidget(_wrap(const LiquidGlassUnreadBadge(0)));
    expect(find.byType(LiquidGlassUnreadBadge), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  test('AppStrings unread semantics pluralizes in Russian', () {
    const strings = AppStrings.ru;
    expect(
      strings.tripsUnreadSemantics(2),
      'Поездки, 2 непрочитанных сообщения',
    );
  });
}
