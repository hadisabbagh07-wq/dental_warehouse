import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/unit_button.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scan_fakes.dart';
import '../../../../helpers/unit_products.dart';
import '../../../../helpers/units_app.dart';

/// Choosing, switching and showing the unit of a product (v15).
void main() {
  final card = find.ancestor(
    of: find.text(unitProduct.name),
    matching: find.byType(ProductCard),
  );
  Finder inCard(Finder f) => find.descendant(of: card.first, matching: f);
  Finder inSheet(String text) => find.descendant(
    of: find.byType(AppBottomSheet),
    matching: find.text(text),
  );
  Finder button(String label) => find.widgetWithText(AppButton, label);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  List<(String?, int)> lines() => [
    for (final i
        in (sl<SaleDraftCubit>().state as SaleDraftReady).invoice.items)
      (i.unitName, i.quantity),
  ];

  testWidgets('catalog: the stock in units; "+" asks, the piece first', (
    tester,
  ) async {
    await pumpUnitsApp(tester);
    expect(find.textContaining('1 كرتونة و3 قطع'), findsOneWidget);
    await tap(tester, inCard(find.byType(AddButton)));
    expect(inSheet('اختر الوحدة'), findsOneWidget);
    expect(inSheet('= 10 قطع'), findsOneWidget);
    expect(inSheet('= 40 قطعة'), findsOneWidget);
    await tester.expectAccessible();
    await tap(tester, button('إضافة إلى الفاتورة'));
    expect(lines(), [('قطعة', 1)]);
    expect(find.text('أُضيف: ${unitProduct.name} (قطعة)'), findsOneWidget);
    expect(inCard(find.byType(UnitButton)), findsOneWidget);
    await tester.expectAccessible();

    // Another unit gets its own line, and the card then counts it.
    await tap(tester, inCard(find.byType(UnitButton)));
    await tap(tester, inSheet('علبة'));
    await tap(tester, button('إضافة إلى الفاتورة'));
    expect(lines(), [('قطعة', 1), ('علبة', 1)]);
    await tap(tester, inCard(find.byTooltip('زيادة الكمية')));
    expect(lines(), [('قطعة', 1), ('علبة', 2)]);
  });

  testWidgets('closing the choice adds nothing', (tester) async {
    await pumpUnitsApp(tester);
    await tap(tester, inCard(find.byType(AddButton)));
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(sl<SaleDraftCubit>().state, isNot(isA<SaleDraftReady>()));
  });

  testWidgets('sale: a found product asks; the line shows its unit and '
      'switches', (tester) async {
    await pumpUnitsApp(tester, location: '/invoices/new');
    await tester.enterText(
      find.descendant(
        of: find.byType(AppSearchField),
        matching: find.byType(EditableText),
      ),
      unitProduct.productCode,
    );
    await settle(tester);
    await tap(tester, inCard(find.byType(AddButton)));
    await tap(tester, inSheet('علبة'));
    await tap(tester, button('إضافة إلى الفاتورة'));
    expect(lines(), [('علبة', 1)]);
    await tester.enterText(find.byType(EditableText).first, '');
    await settle(tester);
    expect(find.text('1 علبة'), findsOneWidget);
    expect(find.text('/ علبة'), findsOneWidget);

    await tap(tester, find.byTooltip('زيادة الكمية'));
    await tap(tester, find.byType(UnitButton));
    // Two cartons are more than the 43 pieces.
    expect(inSheet('المتوفر لا يكفي'), findsOneWidget);
    await tap(tester, inSheet('قطعة'));
    await tap(tester, button('اعتماد الوحدة'));
    expect(lines(), [('قطعة', 2)]);
  });

  testWidgets('a unit that is already on the invoice: the reason', (
    tester,
  ) async {
    await pumpUnitsApp(tester, location: '/invoices/new');
    final sale = sl<SaleDraftCubit>();
    await sale.addProduct(1, unit: unitProduct.unit(1));
    await sale.addProduct(1, unit: unitProduct.unit(2));
    await settle(tester);
    await tap(tester, find.byType(UnitButton).first);
    await tap(tester, inSheet('علبة'));
    await tap(tester, button('اعتماد الوحدة'));
    expect(lines(), [('قطعة', 1), ('علبة', 1)]);
    expect((sale.state as SaleDraftReady).error?.message, isNotNull);
    expect(
      find.text((sale.state as SaleDraftReady).error!.message!),
      findsOneWidget,
    );
  });

  testWidgets('scanner: a box barcode adds a box; a product code asks', (
    tester,
  ) async {
    await pumpUnitsApp(tester, location: '/invoices/new');
    await tester.tap(find.byType(ScanButton));
    await settle(tester);
    final camera = sl<ScannerViewFactory>() as FakeScannerViewFactory;
    Future<void> read(String code) async {
      camera.read(code);
      await settle(tester);
    }

    await read('6291000009016');
    expect(lines(), [('علبة', 1)]);
    expect(find.text('أُضيف: ${unitProduct.name} (1 علبة)'), findsOneWidget);
    await read(unitProduct.productCode);
    expect(inSheet('اختر الوحدة'), findsOneWidget);
    await tap(tester, button('إضافة إلى الفاتورة'));
    expect(lines(), [('علبة', 1), ('قطعة', 1)]);
  });

  testWidgets('a return keeps the unit of its line', (tester) async {
    final sales = await pumpUnitsApp(tester, token: adminToken);
    final id = await sellUnits(sales);
    await goTo(tester, '/invoices/$id');
    expect(find.text('2 علبة ×'), findsOneWidget);
    await goTo(tester, '/invoices/$id/return');
    expect(find.text('بيع 2 علبة · يمكن إرجاع 2 علبة'), findsOneWidget);
    expect(find.byType(UnitButton), findsNothing);
    await tap(tester, button('إرجاع').last);
    expect(find.text('إرجاع 1 × ${unitProduct.name} (علبة)؟'), findsOneWidget);
    await tester.tap(button('إرجاع').last);
    await settle(tester);
    expect(find.text('1 × ${unitProduct.name} (علبة)'), findsOneWidget);
  });
}
