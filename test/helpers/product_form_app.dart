import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog_app.dart';
import 'customers_app.dart' show adminToken, settle;

// "إضافة منتج" helpers shared by its widget and golden tests.

/// The text field labelled [label].
Finder formField(String label) => find.widgetWithText(AppTextField, label);

/// The form is a lazy list: scroll until [finder] is built and shown.
Future<void> showInForm(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    up ? -200 : 200,
    scrollable: find
        .descendant(
          of: find.byType(ProductFormScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await settle(tester);
}

Future<void> tapInForm(WidgetTester tester, Finder finder) async {
  if (find.byType(ProductFormScreen).evaluate().isNotEmpty) {
    await showInForm(tester, finder);
  }
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> enterInForm(WidgetTester tester, String label, String text) async {
  await showInForm(tester, formField(label));
  await tester.enterText(
    find.descendant(of: formField(label), matching: find.byType(TextField)),
    text,
  );
  await settle(tester);
}

/// Opens the form from the catalog's "إضافة منتج" action (admin).
Future<ScriptedCatalogRepo> openProductForm(
  WidgetTester tester, {
  bool dark = false,
  double textScale = 1,
}) async {
  final repo = await pumpCatalogApp(
    tester,
    token: adminToken,
    dark: dark,
    textScale: textScale,
  );
  await tapInForm(tester, find.byTooltip('إضافة منتج'));
  expect(find.byType(ProductFormScreen), findsOneWidget);
  return repo;
}

/// A complete dental product, in pounds.
Future<void> fillDentalProduct(
  WidgetTester tester, {
  String code = 'NEW-001',
}) async {
  await enterInForm(tester, 'اسم المنتج', 'كومبوزيت تجريبي A2');
  await tapInForm(tester, find.text('مستلزمات طب الأسنان'));
  await tapInForm(tester, find.text('حشوات وكومبوزيت'));
  await enterInForm(tester, 'سعر التكلفة', '97500');
  await enterInForm(tester, 'سعر الطبيب', '130000');
  await enterInForm(tester, 'سعر الطالب', '111800');
  await enterInForm(tester, 'رمز المنتج (اختياري)', code);
  await enterInForm(tester, 'الكمية الأولية (اختياري)', '40');
}
