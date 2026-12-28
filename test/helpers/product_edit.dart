import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'customers_app.dart' show settle;

/// Scrolls the product details to the stock and codes cards (the end).
Future<void> scrollToCodes(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
  await settle(tester);
}
