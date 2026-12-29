@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/new_purchase_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, pumpCustomersApp, settle;
import '../../../../helpers/units_app.dart';

/// "فاتورة شراء جديدة" (admin): the empty form (today, update cost on),
/// search results, a product line (new prices named by its category), what
/// is missing on save, an unknown barcode with the server's message, and
/// the form at 1.3x text. These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Finder scrollable() => find
      .descendant(
        of: find.byType(NewPurchaseScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> show(WidgetTester tester, Finder f, {bool up = false}) async {
    await tester.scrollUntilVisible(
      f,
      up ? -200 : 200,
      scrollable: scrollable(),
    );
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await show(tester, field);
    await tester.enterText(
      find.descendant(of: field, matching: find.byType(TextField)),
      text,
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await show(tester, f);
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> open(
    WidgetTester tester, {
    bool dark = false,
    double textScale = 1,
  }) => pumpCustomersApp(
    tester,
    token: adminToken,
    location: '/purchases/new',
    dark: dark,
    textScale: textScale,
  );

  final search = find.byType(AppSearchField);
  Finder field(String label) => find.widgetWithText(AppTextField, label);
  final save = find.widgetWithText(AppButton, 'حفظ فاتورة الشراء');
  final add = find.byIcon(Icons.add_circle_outline_rounded);

  Future<void> addComposite(WidgetTester tester) async {
    await type(tester, search, 'CMP-101');
    await tap(tester, add.first);
  }

  for (final (theme, dark) in [('light', false), ('dark', true)]) {
    testWidgets('empty $theme', (tester) async {
      await open(tester, dark: dark);
      await shoot(tester, 'new_purchase_empty_$theme');
    });

    testWidgets('a product line $theme', (tester) async {
      await open(tester, dark: dark);
      await type(tester, field('اسم المورّد'), 'مستودع حلب');
      await addComposite(tester);
      await type(tester, field('الكمية'), '24');
      await type(tester, field('تكلفة الوحدة'), '4500');
      await type(tester, field('سعر الطبيب الجديد (اختياري)'), '6200');
      await show(tester, field('الكمية'), up: true);
      await tester.ensureVisible(find.text('المنتجات'));
      await shoot(tester, 'new_purchase_line_$theme');
    });
  }

  testWidgets('a line bought by the box', (tester) async {
    await pumpUnitsApp(tester, token: adminToken, location: '/purchases/new');
    await type(tester, field('اسم المورّد'), 'مستودع حلب');
    await addComposite(tester);
    await show(tester, find.text('علبة = 10 قطع'));
    await tap(tester, find.text('علبة = 10 قطع'));
    await type(tester, field('الكمية (علبة)'), '4');
    await type(tester, field('تكلفة الوحدة (علبة)'), '40');
    await show(tester, find.text('المنتجات'), up: true);
    await tester.ensureVisible(find.text('المنتجات'));
    await shoot(tester, 'new_purchase_units_light');
  });

  testWidgets('search results', (tester) async {
    await open(tester);
    await type(tester, search, 'كومبوزيت');
    await tester.ensureVisible(search);
    await shoot(tester, 'new_purchase_search_light');
  });

  testWidgets('a new price typed as zero is refused', (tester) async {
    await open(tester);
    await type(tester, field('اسم المورّد'), 'مستودع حلب');
    await addComposite(tester);
    await type(tester, field('تكلفة الوحدة'), '4500');
    await type(tester, field('سعر الطبيب الجديد (اختياري)'), '0');
    await tap(tester, save);
    await show(tester, field('تكلفة الوحدة'), up: true);
    await tester.ensureVisible(field('تكلفة الوحدة'));
    await shoot(tester, 'new_purchase_price_zero_light');
  });

  testWidgets('what is missing on save', (tester) async {
    await open(tester);
    await tap(tester, save);
    await show(tester, field('اسم المورّد'), up: true);
    await shoot(tester, 'new_purchase_errors_light');
  });

  testWidgets("an unknown barcode: the server's message on its line", (
    tester,
  ) async {
    await open(tester);
    await type(tester, field('اسم المورّد'), 'مستودع حلب');
    await type(tester, search, '0000000000000');
    await tap(
      tester,
      find.widgetWithText(AppButton, 'إضافة بالباركود 0000000000000'),
    );
    await type(tester, field('تكلفة الوحدة'), '3000');
    await tap(tester, save);
    await show(tester, find.text('باركود 0000000000000'), up: true);
    await tester.ensureVisible(find.text('باركود 0000000000000'));
    await shoot(tester, 'new_purchase_unknown_barcode_light');
  });

  testWidgets('the form at 1.3x text', (tester) async {
    await open(tester, textScale: 1.3);
    await addComposite(tester);
    await show(tester, field('الكمية'), up: true);
    await shoot(tester, 'new_purchase_light_text130');
  });
}
