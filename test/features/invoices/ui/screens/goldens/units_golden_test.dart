@Tags(['golden'])
library;

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/unit_button.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../../helpers/scan_fakes.dart';
import '../../../../../helpers/unit_products.dart';
import '../../../../../helpers/units_app.dart';

/// Units of measure in the catalog, the sale, the scanner, an invoice and
/// its return, light and dark and at 1.3x text. These images are the PR
/// screenshots.
/// Generate on Linux only: flutter test --update-goldens --tags golden
void main() {
  Future<void> shoot(WidgetTester tester, String name) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(App), matchesGoldenFile('$name.png'));
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  final cards = find.byType(ProductCard);
  Finder inFirst(Type type) =>
      find.descendant(of: cards.first, matching: find.byType(type));

  Future<void> addUnits() async {
    final sale = sl<SaleDraftCubit>();
    await sale.addProduct(1, unit: unitProduct.unit(2), quantity: 2);
    await sale.addProduct(1, unit: unitProduct.unit(1), quantity: 3);
  }

  for (final (name, dark, scale) in [
    ('light', false, 1.0),
    ('dark', true, 1.0),
    ('text130', false, 1.3),
  ]) {
    testWidgets('choosing the unit $name', (tester) async {
      await pumpUnitsApp(tester, dark: dark, textScale: scale);
      await tap(tester, inFirst(AddButton));
      await shoot(tester, 'units_picker_$name');
    });

    testWidgets('a product in the invoice $name', (tester) async {
      await pumpUnitsApp(tester, dark: dark, textScale: scale);
      await tap(tester, inFirst(AddButton));
      await tap(tester, find.text('علبة').last);
      await tap(tester, find.widgetWithText(AppButton, 'إضافة إلى الفاتورة'));
      await tap(tester, find.byTooltip('زيادة الكمية'));
      // Back to the top: the whole card.
      await tester.flingFrom(
        const Offset(180, 330),
        const Offset(0, 300),
        3000,
      );
      await shoot(tester, 'units_catalog_$name');
    });

    testWidgets('the lines of a sale $name', (tester) async {
      await pumpUnitsApp(
        tester,
        dark: dark,
        textScale: scale,
        location: '/invoices/new',
      );
      await addUnits();
      await settle(tester);
      await shoot(tester, 'units_sale_$name');
    });
  }

  testWidgets('switching a line, and why it was refused', (tester) async {
    await pumpUnitsApp(tester, location: '/invoices/new');
    await addUnits();
    await settle(tester);
    await tap(tester, find.byType(UnitButton).first);
    await shoot(tester, 'units_switch_light');
    await tap(tester, find.text('قطعة').last);
    await tap(tester, find.widgetWithText(AppButton, 'اعتماد الوحدة'));
    await shoot(tester, 'units_refused_light');
  });

  testWidgets('a box scanned into the sale', (tester) async {
    await pumpUnitsApp(tester, location: '/invoices/new');
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    (sl<ScannerViewFactory>() as FakeScannerViewFactory).read('6291000009016');
    await settle(tester);
    await shoot(tester, 'units_scan_added_light');
  });

  testWidgets('an invoice with units and its return', (tester) async {
    final sales = await pumpUnitsApp(tester, token: adminToken);
    final id = await sellUnits(sales);
    await goTo(tester, '/invoices/$id');
    await shoot(tester, 'units_invoice_light');
    await goTo(tester, '/invoices/$id/return');
    await shoot(tester, 'units_return_light');
  });
}
