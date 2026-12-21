import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/new_purchase_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchase_details_screen.dart';
import 'package:dental_warehouse/features/purchases/ui/screens/purchases_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/customers_app.dart'
    show adminToken, pumpCustomersApp, settle;
import '../../../helpers/pump_component.dart';

FakePurchasesRepo get _server => sl<PurchasesRepo>() as FakePurchasesRepo;

Finder _field(String label) => find.widgetWithText(AppTextField, label);

Finder get _scrollable => find
    .descendant(
      of: find.byType(NewPurchaseScreen),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _show(WidgetTester tester, Finder f, {bool up = false}) =>
    tester.scrollUntilVisible(f, up ? -200 : 200, scrollable: _scrollable);

Future<void> _type(
  WidgetTester tester,
  String label,
  String text, {
  int index = 0,
}) async {
  final field = _field(label).at(index);
  await _show(tester, field);
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(TextField)),
    text,
  );
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await _show(tester, f);
  await tester.ensureVisible(f);
  await settle(tester);
  await tester.tap(f);
  await settle(tester);
}

Future<void> _search(WidgetTester tester, String text) async {
  final field = find.byType(AppSearchField);
  await _show(tester, field);
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(TextField)),
    text,
  );
  await settle(tester);
}

/// The system back gesture.
Future<void> _back(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
  await navigator.maybePop();
  await settle(tester);
}

final Finder _save = find.widgetWithText(AppButton, 'حفظ فاتورة الشراء');

/// From home: "فواتير الشراء", then "فاتورة شراء جديدة".
Future<void> _open(WidgetTester tester) async {
  await pumpCustomersApp(tester, token: adminToken, location: '/purchases');
  await tester.tap(find.widgetWithText(AppButton, 'فاتورة شراء جديدة'));
  await settle(tester);
  expect(find.byType(NewPurchaseScreen), findsOneWidget);
}

void main() {
  testWidgets('a product found by search is entered; the purchase opens '
      'with no cost, and the list shows it on top', (tester) async {
    await _open(tester);
    expect(find.text('اليوم'), findsOneWidget);
    await _type(tester, 'اسم المورّد', 'مستودع حلب');
    await _search(tester, 'CMP-101');
    await _tap(tester, find.byIcon(Icons.add_circle_outline_rounded).first);
    expect(find.byType(AppSearchField), findsOneWidget);
    await _type(tester, 'الكمية', '12');
    await _type(tester, 'تكلفة الوحدة', '7150');
    await _tap(tester, _save);
    expect(find.byType(PurchaseDetailsScreen), findsOneWidget);
    expect(find.text('مستودع حلب'), findsOneWidget);
    expect(find.text('الكمية 12'), findsOneWidget);
    expect(find.text('التكاليف لا تظهر في التطبيق.'), findsOneWidget);
    expect(find.textContaining('7,150'), findsNothing);
    expect(find.textContaining('ل.س'), findsNothing);
    expect(find.textContaining(r'$'), findsNothing);
    await _back(tester);
    expect(find.byType(PurchasesScreen), findsOneWidget);
    expect(find.text('PUR-202612-00004'), findsOneWidget);
  });

  testWidgets('saving with nothing typed names what is missing', (
    tester,
  ) async {
    await _open(tester);
    await _tap(tester, _save);
    await _show(tester, find.text('اكتب اسم المورّد.'), up: true);
    expect(find.text('اكتب اسم المورّد.'), findsOneWidget);
    await _show(tester, find.text('ضيف منتج واحد على الأقل لفاتورة الشراء.'));
    expect(
      find.text('ضيف منتج واحد على الأقل لفاتورة الشراء.'),
      findsOneWidget,
    );
  });

  testWidgets('a line with no cost is marked; new prices take the '
      "category's names", (tester) async {
    await _open(tester);
    await _type(tester, 'اسم المورّد', 'مستودع حلب');
    await _search(tester, 'CMP-101');
    await _tap(tester, find.byIcon(Icons.add_circle_outline_rounded).first);
    await _show(tester, find.text('سعر الطبيب الجديد (اختياري)'));
    expect(find.text('سعر الطالب الجديد (اختياري)'), findsOneWidget);
    expect(find.textContaining('السعر الأول'), findsNothing);
    // The optional prices start empty, with no "0".
    for (final label in [
      'سعر الطبيب الجديد (اختياري)',
      'سعر الطالب الجديد (اختياري)',
    ]) {
      final field = find.descendant(
        of: _field(label),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
      expect(
        find.descendant(of: _field(label), matching: find.text('0')),
        findsNothing,
      );
    }
    await _type(tester, 'سعر الطبيب الجديد (اختياري)', '0');
    await _tap(tester, _save);
    await _show(tester, find.text('أدخل سعراً أكبر من صفر'), up: true);
    expect(find.text('أدخل سعراً أكبر من صفر'), findsOneWidget);
    await _show(tester, find.text('اكتب تكلفة الوحدة.'), up: true);
    expect(find.text('اكتب تكلفة الوحدة.'), findsOneWidget);
  });

  testWidgets("an unknown code is added by barcode and the server's 404 "
      'shows on that line', (tester) async {
    await _open(tester);
    await _type(tester, 'اسم المورّد', 'مستودع حلب');
    await _search(tester, '0000000000000');
    expect(find.text('لا يوجد منتج بهذا البحث.'), findsOneWidget);
    await _tap(
      tester,
      find.widgetWithText(AppButton, 'إضافة بالباركود 0000000000000'),
    );
    expect(find.text('باركود 0000000000000'), findsOneWidget);
    expect(find.text('سعر 1 الجديد (اختياري)'), findsOneWidget);
    await _type(tester, 'تكلفة الوحدة', '3');
    await _tap(tester, _save);
    await _show(
      tester,
      find.text('لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.'),
      up: true,
    );
    expect(
      find.text('لا يوجد منتج بهذا الباركود. ضيف المنتج أولاً.'),
      findsOneWidget,
    );
    expect(find.byType(NewPurchaseScreen), findsOneWidget);
  });

  testWidgets('a line can be removed', (tester) async {
    await _open(tester);
    await _search(tester, 'CMP-101');
    await _tap(tester, find.byIcon(Icons.add_circle_outline_rounded).first);
    final remove = find.byIcon(Icons.delete_outline_rounded);
    expect(remove, findsOneWidget);
    await _tap(tester, remove);
    expect(remove, findsNothing);
    expect(
      find.text('ابحث عن منتج واضغط عليه لإضافته إلى الفاتورة.'),
      findsOneWidget,
    );
  });

  testWidgets('offline: the save fails with the offline banner, values kept', (
    tester,
  ) async {
    await _open(tester);
    await _type(tester, 'اسم المورّد', 'مستودع حلب');
    await _search(tester, 'CMP-101');
    await _tap(tester, find.byIcon(Icons.add_circle_outline_rounded).first);
    await _type(tester, 'تكلفة الوحدة', '7150');
    _server.offline = true;
    await _tap(tester, _save);
    expect(find.byType(NewPurchaseScreen), findsOneWidget);
    await _show(tester, find.text('لا يوجد اتصال بالإنترنت'));
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    await _show(tester, _field('تكلفة الوحدة'), up: true);
    expect(
      find.descendant(of: _field('تكلفة الوحدة'), matching: find.text('7,150')),
      findsOneWidget,
    );
  });

  testWidgets('leaving with typed changes asks first', (tester) async {
    await _open(tester);
    await _type(tester, 'اسم المورّد', 'مستودع حلب');
    await _back(tester);
    expect(find.byType(NewPurchaseScreen), findsOneWidget);
    expect(find.text('الخروج دون حفظ'), findsOneWidget);
  });

  testWidgets('the form is accessible', (tester) async {
    await _open(tester);
    await tester.expectAccessible();
  });
}
