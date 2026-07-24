import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mvp/ui/my_app.dart';

void main() {
  testWidgets('MyApp renders an injected root without external bootstrap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MyApp(home: Center(child: Text('test-root'))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WidgetsApp), findsOneWidget);
    expect(find.text('test-root'), findsOneWidget);
  });
}
