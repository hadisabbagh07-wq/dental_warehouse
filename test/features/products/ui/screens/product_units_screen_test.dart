import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_details_screen.dart';
import 'package:dental_warehouse/features/products/ui/screens/product_units_screen.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/catalog_app.dart';
import '../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../helpers/product_form_app.dart';
import '../../../../helpers/pump_component.dart';
import '../../../../helpers/scan_fakes.dart';
import '../../../../helpers/units_app.dart';

void main() {
  Finder button(String label) => find.widgetWithText(AppButton, label);
  Finder field(String label) => find.widgetWithText(AppTextField, label);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(
      find.descendant(of: field(label), matching: find.byType(TextField)),
      text,
    );
    await settle(tester);
  }

  Future<ScriptedCatalogRepo> open(
    WidgetTester tester, {
    int id = 1,
    String token = adminToken,
  }) => pumpCatalogApp(
    tester,
    token: token,
    location: '/products/$id',
    seed: unitCatalog,
  );

  Future<void> toEditor(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(
      button(label),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, button(label));
    // The form is long: build all of it.
    expect(find.byType(ProductUnitsScreen), findsOneWidget);
  }

  Future<void> showField(WidgetTester tester, Finder f, [double by = 200]) =>
      tester.scrollUntilVisible(
        f,
        by,
        scrollable: find
            .descendant(
              of: find.byType(ProductUnitsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );

  testWidgets('details: the units and their prices; a worker cannot edit', (
    tester,
  ) async {
    await open(tester, token: workerToken);
    await tester.scrollUntilVisible(
      find.text('الوحدات'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    expect(find.text('= 10 قطع'), findsOneWidget);
    expect(button('تعديل الوحدات'), findsNothing);
    expect(find.text('غير محدد'), findsOneWidget);
  });

  testWidgets('admin: adds a box with the camera to a product without units', (
    tester,
  ) async {
    final repo = await open(tester, id: 2);
    await toEditor(tester, 'إضافة وحدات');
    expect(tester.widget<AppButton>(button('حفظ الوحدات')).onPressed, isNull);
    await tap(tester, find.text('قطعة'));
    await tap(tester, button('إضافة وحدة أكبر'));
    await tap(tester, find.text('علبة').last);
    await type(tester, 'كم قطعة فيها؟', '10');
    await tester.expectAccessible();
    await type(tester, 'سعر الطبيب (اختياري)', '50000');
    await showField(tester, find.byTooltip('مسح الباركود بالكاميرا'));
    await tap(tester, find.byTooltip('مسح الباركود بالكاميرا'));
    (sl<ScannerViewFactory>() as FakeScannerViewFactory).read('2000000122090');
    await settle(tester);
    expect(find.text('2000000122090'), findsOneWidget);
    await showField(tester, button('حفظ الوحدات'));
    await tap(tester, button('حفظ الوحدات'));
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    expect(find.text('تم حفظ الوحدات'), findsOneWidget);
    final saved = (await repo.inner.latest(2)).dataOrNull!;
    expect(saved.units.map((u) => (u.name, u.factor, u.barcode)), [
      ('قطعة', 1, saved.barcode),
      ('علبة', 10, '2000000122090'),
    ]);
  });

  testWidgets('another base unit with stock: the server message stays on '
      'the screen', (tester) async {
    await open(tester);
    await toEditor(tester, 'تعديل الوحدات');
    await tap(tester, find.text('زوج').first);
    await showField(tester, button('حفظ الوحدات'));
    await tap(tester, button('حفظ الوحدات'));
    expect(find.textContaining('صفّر المخزون'), findsOneWidget);
    expect(find.byType(ProductUnitsScreen), findsOneWidget);
    // Leaving asks first.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('الخروج دون حفظ'), findsOneWidget);
  });

  testWidgets('removing the units asks first', (tester) async {
    final repo = await open(tester);
    await toEditor(tester, 'تعديل الوحدات');
    await showField(tester, button('بدون وحدات'));
    await tap(tester, button('بدون وحدات'));
    await showField(tester, button('حفظ الوحدات'));
    await tap(tester, button('حفظ الوحدات'));
    expect(find.text('إزالة وحدات المنتج؟'), findsOneWidget);
    await tap(tester, button('إزالة الوحدات'));
    expect((await repo.inner.latest(1)).dataOrNull!.units, isEmpty);
  });

  testWidgets('offline: the reason, then retry opens the form', (tester) async {
    final repo = await open(tester);
    repo.inner.offline = true;
    await toEditor(tester, 'تعديل الوحدات');
    expect(button('إضافة وحدة أكبر'), findsNothing);
    repo.inner.offline = false;
    await tap(tester, find.text('إعادة المحاولة'));
    expect(find.text('الوحدة الأساسية'), findsOneWidget);
  });

  testWidgets('add product: units are asked for, then saved with it', (
    tester,
  ) async {
    final repo = await openProductForm(tester);
    await fillDentalProduct(tester);
    await tapInForm(tester, button('إضافة وحدات'));
    await tapInForm(tester, find.text('قطعة'));
    expect(
      find.widgetWithText(AppTextField, 'الكمية الأولية (اختياري) (قطعة)'),
      findsOneWidget,
    );
    await tapInForm(tester, button('إضافة وحدة أكبر'));
    await tapInForm(tester, find.text('كرتونة').last);
    await enterInForm(tester, 'كم قطعة فيها؟', '12');
    await tapInForm(tester, button('حفظ المنتج'));
    expect(find.byType(ProductDetailsScreen), findsOneWidget);
    final all = (await repo.inner.byCode('NEW-001')).dataOrNull!;
    expect(all.units.map((u) => (u.name, u.factor)), [
      ('قطعة', 1),
      ('كرتونة', 12),
    ]);
  });
}
