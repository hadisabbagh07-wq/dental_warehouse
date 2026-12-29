@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_units_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/catalog_app.dart';
import '../../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../../helpers/product_form_app.dart';
import '../../../../../helpers/units_app.dart';

/// The units of a product (admin): on its details, in "وحدات المنتج" and in
/// "إضافة منتج". These images are the PR screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text130', false, 1.3),
  ]) {
    testWidgets('product details $name', (tester) async {
      await pumpCatalogApp(
        tester,
        token: dark ? workerToken : adminToken,
        dark: dark,
        textScale: scale,
        location: '/products/1',
        seed: unitCatalog,
      );
      await tester.scrollUntilVisible(
        find.text('الوحدات'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await Scrollable.ensureVisible(tester.element(find.text('الوحدات')));
      await shoot(tester, 'units_details_$name');
    });

    testWidgets('the units form $name', (tester) async {
      await pumpCatalogApp(
        tester,
        token: adminToken,
        dark: dark,
        textScale: scale,
        location: '/products/1/units',
        seed: unitCatalog,
      );
      await shoot(tester, 'units_edit_$name');
    });
  }

  testWidgets('the end of the units form', (tester) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1/units',
      seed: unitCatalog,
    );
    await tester.fling(
      find
          .descendant(
            of: find.byType(ProductUnitsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, -3000),
      5000,
    );
    await settle(tester);
    await shoot(tester, 'units_edit_end_light');
  });

  testWidgets('a new product with units', (tester) async {
    await openProductForm(tester);
    await fillDentalProduct(tester);
    await tapInForm(tester, find.widgetWithText(AppButton, 'إضافة وحدات'));
    await tapInForm(tester, find.text('قطعة'));
    await tapInForm(tester, find.widgetWithText(AppButton, 'إضافة وحدة أكبر'));
    await tapInForm(tester, find.text('علبة').last);
    await enterInForm(tester, 'كم قطعة فيها؟', '10');
    await tester.ensureVisible(find.text('الوحدة الأساسية'));
    await shoot(tester, 'units_form_light');
  });
}
