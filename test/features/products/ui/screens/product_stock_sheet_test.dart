import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/widgets/stock_count_sheet_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/product_edit.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scripted_editor.dart';
import '../../../../helpers/unit_products.dart';

final Finder _fields = find.descendant(
  of: find.byType(StockCountSheetWidget),
  matching: find.byType(TextField),
);

Future<void> _open(WidgetTester tester) async {
  await scrollToCodes(tester);
  await scrollToStockEdit(tester);
  await tester.tap(find.text('تعديل الكمية'));
  await settle(tester);
}

Future<void> _count(WidgetTester tester, String text) async {
  await tester.enterText(_fields.first, text);
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await settle(tester);
  await tester.tap(find.text(text));
  await settle(tester);
}

VoidCallback? _save(WidgetTester tester) => tester
    .widget<AppButton>(find.widgetWithText(AppButton, 'حفظ الكمية'))
    .onPressed;

void main() {
  testWidgets('a worker has no "تعديل الكمية"', (tester) async {
    await pumpCatalogApp(tester, location: '/products/1');
    await scrollToCodes(tester);
    expect(find.text('تعديل الكمية'), findsNothing);
  });

  testWidgets('the difference follows the typing', (tester) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    await _open(tester);
    expect(_save(tester), isNull);
    await tester.expectAccessible();

    await _count(tester, '45');
    expect(find.text('ستزيد 5'), findsOneWidget);
    expect(_save(tester), isNotNull);
    await _count(tester, '37');
    expect(find.text('ستنقص 3'), findsOneWidget);
    await _count(tester, '40');
    expect(find.text('لا تغيير'), findsOneWidget);
    expect(_save(tester), isNull);
    await _count(tester, '-1');
    expect(find.text('لا يمكن أن تكون الكمية أقل من صفر.'), findsOneWidget);
    expect(_save(tester), isNull);
  });

  testWidgets('saves with a reason and shows the new quantity', (tester) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
    );
    await _open(tester);
    await _count(tester, '37');
    await _tap(tester, 'حفظ الكمية');
    expect(find.text('اختر سبب التعديل.'), findsOneWidget);
    expect(repo.inner.stockMovements, isEmpty);

    await _tap(tester, 'أخرى');
    await _tap(tester, 'حفظ الكمية');
    expect(find.text('اكتب سبب التعديل.'), findsOneWidget);
    await tester.enterText(_fields.last, 'عينة للعرض');
    await settle(tester);
    await _tap(tester, 'حفظ الكمية');
    expect(find.byType(StockCountSheetWidget), findsNothing);
    expect(find.text('تم تعديل الكمية إلى 37'), findsOneWidget);
    expect(find.text('37'), findsOneWidget);
    expect(repo.inner.stockMovements, [
      (productId: 1, quantity: -3, note: 'عينة للعرض'),
    ]);
  });

  testWidgets('units: the split shows and the count is in the base unit', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      seed: [unitProduct],
    );
    // On the card, then on the sheet above it.
    final split = find.text('1 كرتونة و3 قطع');
    await tester.scrollUntilVisible(
      split,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(split, findsOneWidget);
    await _open(tester);
    expect(
      find.descendant(of: find.byType(StockCountSheetWidget), matching: split),
      findsOneWidget,
    );
    expect(find.text('العدد الفعلي (قطعة)'), findsOneWidget);
  });

  testWidgets('stock sold meanwhile: the new number, then confirm again', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
    );
    await _open(tester);
    await _count(tester, '45');
    await _tap(tester, 'جرد');
    await repo.inner.adjustStock(1, difference: -2, note: 'x');
    repo.inner.stockMovements.clear();
    await _tap(tester, 'حفظ الكمية');
    expect(find.textContaining('تغيّرت الكمية إلى 38'), findsOneWidget);
    expect(find.text('ستزيد 7'), findsOneWidget);
    expect(repo.inner.stockMovements, isEmpty);

    await _tap(tester, 'تأكيد الكمية');
    expect(find.text('تم تعديل الكمية إلى 45'), findsOneWidget);
    expect(repo.inner.stockMovements.single.quantity, 7);
  });

  testWidgets("a refusal shows the server's message and stays open", (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      editor: RefusingEditor(
        fakeCatalog.first,
        const ApiError(ApiErrorType.conflict, message: 'تعذّر تعديل المخزون'),
      ),
    );
    await _open(tester);
    await _count(tester, '45');
    await _tap(tester, 'تالف');
    await _tap(tester, 'حفظ الكمية');
    expect(find.text('تعذّر تعديل المخزون'), findsOneWidget);
    expect(find.byType(StockCountSheetWidget), findsOneWidget);
  });
}
