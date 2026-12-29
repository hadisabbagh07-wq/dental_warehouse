import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_card_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'customers_app.dart' show settle;

/// Scrolls the product details to the stock and codes cards (the end), and
/// for an admin to the box texts under them.
Future<void> scrollToCodes(WidgetTester tester) async {
  Future<void> toEnd() async {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await settle(tester);
  }

  await toEnd();
  // The list only knows its real end once its last card is built.
  if (find.byType(RecognitionTextsCardWidget).evaluate().isNotEmpty) {
    await toEnd();
  }
}

/// From the end back up to "تعديل الكمية": the page of a product with units
/// is tall, and builds only what is near the screen.
Future<void> scrollToStockEdit(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('تعديل الكمية'),
    -200,
    scrollable: find.byType(Scrollable).last,
  );
  await settle(tester);
}
