import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/widgets/misc/bar_action_bottom.dart';

void main() {
  testWidgets('lays out an icon and long label at narrow widths', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MyApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: BottomActionBar(
              price: r'$1,999',
              buttonText: 'View this item at the external retailer',
              buttonIcon: HugeIcons.strokeRoundedShoppingBag01,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(r'$1,999'), findsOneWidget);
    expect(
      find.text('View this item at the external retailer'),
      findsOneWidget,
    );
    expect(find.byType(HugeIcon), findsOneWidget);
  });
}
