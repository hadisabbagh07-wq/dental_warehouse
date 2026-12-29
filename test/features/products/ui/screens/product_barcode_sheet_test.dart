import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/ui/widgets/barcode_sheet_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart' show adminToken, settle;
import '../../../../helpers/fake_connection.dart';
import '../../../../helpers/product_edit.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scan_fakes.dart';
import '../../../../helpers/scripted_editor.dart';
import '../../../../helpers/unit_products.dart';

final Finder _field = find.descendant(
  of: find.byType(BarcodeSheetWidget),
  matching: find.byType(TextField),
);

VoidCallback? _button(WidgetTester tester, String label) =>
    tester.widget<AppButton>(find.widgetWithText(AppButton, label)).onPressed;

void main() {
  final noBarcode = fakeCatalog.firstWhere((p) => p.id == 9);

  testWidgets('a worker sees the barcodes and no button', (tester) async {
    await pumpCatalogApp(tester, location: '/products/1', seed: [unitProduct]);
    await scrollToCodes(tester);
    expect(find.text('الباركود (علبة)'), findsOneWidget);
    expect(find.text('6291000009016'), findsOneWidget);
    expect(find.text('بدون باركود'), findsOneWidget);
    expect(find.text('إضافة'), findsNothing);
    expect(find.text('تعديل'), findsNothing);
  });

  testWidgets('no barcode: "إضافة" saves a typed one', (tester) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/9',
    );
    await scrollToCodes(tester);
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    expect(find.text('إضافة باركود'), findsOneWidget);
    expect(find.text('حذف الباركود'), findsNothing);
    expect(_button(tester, 'حفظ الباركود'), isNull);
    await tester.expectAccessible();

    await tester.enterText(_field, '٦٢٩١٠٠٠٠٠٠٩٩٩');
    await settle(tester);
    await tester.tap(find.text('حفظ الباركود'));
    await settle(tester);
    expect(find.byType(BarcodeSheetWidget), findsNothing);
    expect(find.text('تم حفظ الباركود'), findsOneWidget);
    expect(find.text('6291000000999'), findsOneWidget);
    expect(
      (await repo.inner.latest(noBarcode.id)).dataOrNull!.barcode,
      '6291000000999',
    );
  });

  testWidgets('the camera fills the field', (tester) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/9');
    await scrollToCodes(tester);
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.byTooltip('مسح الباركود بالكاميرا'));
    await settle(tester);
    (sl<ScannerViewFactory>() as FakeScannerViewFactory).read('4006381333931');
    await settle(tester);
    expect(find.byType(BarcodeSheetWidget), findsOneWidget);
    expect(tester.widget<TextField>(_field).controller!.text, '4006381333931');
    expect(_button(tester, 'حفظ الباركود'), isNotNull);
  });

  testWidgets('a barcode of another unit of the product names the unit', (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      seed: [unitProduct],
    );
    await scrollToCodes(tester);
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    await tester.enterText(_field, '6291000009016');
    await settle(tester);
    await tester.tap(find.text('حفظ الباركود'));
    await settle(tester);
    expect(
      find.text('هذا الباركود مستخدم للمنتج ${unitProduct.name} (علبة)'),
      findsOneWidget,
    );
  });

  testWidgets('a barcode of another product names it and is not saved', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/9',
    );
    await scrollToCodes(tester);
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    await tester.enterText(_field, fakeCatalog.first.barcode!);
    await settle(tester);
    await tester.tap(find.text('حفظ الباركود'));
    await settle(tester);
    expect(
      find.text('هذا الباركود مستخدم للمنتج ${fakeCatalog.first.name}'),
      findsOneWidget,
    );
    expect((await repo.inner.latest(9)).dataOrNull!.barcode, isNull);

    await tester.enterText(_field, '629');
    await settle(tester);
    expect(find.textContaining('هذا الباركود مستخدم'), findsNothing);
  });

  testWidgets('"حذف الباركود" asks first, then removes it', (tester) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    await scrollToCodes(tester);
    await tester.tap(find.text('تعديل'));
    await settle(tester);
    await tester.tap(find.text('حذف الباركود'));
    await settle(tester);
    expect(find.text('حذف الباركود؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await settle(tester);
    expect(find.byType(BarcodeSheetWidget), findsOneWidget);

    await tester.tap(find.text('حذف الباركود'));
    await settle(tester);
    await tester.tap(find.text('حذف الباركود').last);
    await settle(tester);
    expect(find.byType(BarcodeSheetWidget), findsNothing);
    expect(find.text('تم حذف الباركود'), findsOneWidget);
    expect(find.text('بدون باركود'), findsOneWidget);
  });

  testWidgets('each unit has its own barcode, set the same way', (
    tester,
  ) async {
    final repo = await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/1',
      seed: [unitProduct],
    );
    await scrollToCodes(tester);
    for (final label in [
      'الباركود (قطعة)',
      'الباركود (علبة)',
      'الباركود (كرتونة)',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    // Only the carton has none.
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    await tester.enterText(_field, '6291000000999');
    await settle(tester);
    await tester.tap(find.text('حفظ الباركود'));
    await settle(tester);
    final units = (await repo.inner.latest(1)).dataOrNull!.units;
    expect(units.map((u) => u.barcode), [
      unitProduct.barcode,
      '6291000009016',
      '6291000000999',
    ]);
    expect(find.text('6291000000999'), findsOneWidget);
  });

  testWidgets("a refusal shows the server's message and stays open", (
    tester,
  ) async {
    await pumpCatalogApp(
      tester,
      token: adminToken,
      location: '/products/9',
      editor: RefusingEditor(
        noBarcode,
        const ApiError(ApiErrorType.permission, message: 'تعذّر حفظ المنتج'),
      ),
    );
    await scrollToCodes(tester);
    await tester.ensureVisible(find.text('إضافة'));
    await settle(tester);
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    await tester.enterText(_field, '6291000000999');
    await settle(tester);
    await tester.tap(find.text('حفظ الباركود'));
    await settle(tester);
    expect(find.text('تعذّر حفظ المنتج'), findsOneWidget);
    expect(find.byType(BarcodeSheetWidget), findsOneWidget);
  });

  testWidgets('offline: the banner shows and the buttons are off', (
    tester,
  ) async {
    await pumpCatalogApp(tester, token: adminToken, location: '/products/1');
    final connection = sl<ConnectionService>() as FakeConnection
      ..set(connected: false);
    await settle(tester);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    await scrollToCodes(tester);
    VoidCallback? edit() => tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'تعديل'))
        .onPressed;
    expect(edit(), isNull);
    expect(_button(tester, 'تعديل الكمية'), isNull);

    connection.set(connected: true);
    await settle(tester);
    expect(edit(), isNotNull);
    expect(_button(tester, 'تعديل الكمية'), isNotNull);
  });
}
