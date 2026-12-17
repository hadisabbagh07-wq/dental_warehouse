import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/customer_picker_sheet_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/sale_app.dart';

Finder _button(String label) => find.widgetWithText(AppButton, label);

void main() {
  /// A sale of 2 × product 1 and 1 × product 2 ([customer] by id), then
  /// the finalize sheet.
  Future<SaleApp> openSheet(
    WidgetTester tester, {
    String token = workerToken,
    int? customer,
    List<(int, int)> items = const [(1, 2), (2, 1)],
  }) async {
    final app = await pumpSaleApp(tester, token: token);
    await seedSale(tester, items: items, customer: customer);
    await tester.tap(_button('حفظ وطباعة'));
    await settle(tester);
    return app;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> typePaid(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(AppTextField, 'المبلغ المدفوع'),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await settle(tester);
  }

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<AppButton>(_button(label)).onPressed != null;

  testWidgets('full payment: the server total, then the receipt', (
    tester,
  ) async {
    final app = await openSheet(tester);
    // Walk-in, first price: 2 × 585,000 + 585,000 = 1,755,000 SYP.
    expect(find.textContaining('1,755,000', findRichText: true), findsWidgets);
    await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.textContaining('فاتورة رقم'), findsOneWidget);
    expect(find.text('المتبقي'), findsNothing);
    // The sale is done: no draft id is kept any more.
    expect(app.drafts.read(workerId.value), isNull);
  });

  testWidgets('partial without a customer: says so; picking one fixes it', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('جزئي'));
    expect(find.text('اختر زبوناً ليُسجَّل الدين عليه.'), findsOneWidget);
    expect(enabled(tester, 'حفظ بدفعة جزئية وطباعة'), isFalse);

    await tap(tester, _button('اختيار زبون'));
    // A server draft can't go back to a walk-in sale.
    expect(
      find.descendant(
        of: find.byType(CustomerPickerSheetWidget),
        matching: find.text('زبون نقدي'),
      ),
      findsNothing,
    );
    await tap(tester, find.text('د. ليلى حداد'));
    expect(find.text('اختر زبوناً ليُسجَّل الدين عليه.'), findsNothing);
    // A paid amount is still needed.
    expect(enabled(tester, 'حفظ بدفعة جزئية وطباعة'), isFalse);
    await typePaid(tester, '500000');
    expect(find.text('500,000'), findsOneWidget);
    await tap(tester, _button('حفظ بدفعة جزئية وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('المتبقي'), findsOneWidget);
    // Paid in SYP, the remaining debt still prints in USD (server amount).
    expect(
      find.descendant(
        of: find
            .ancestor(of: find.text('المتبقي'), matching: find.byType(Row))
            .first,
        matching: find.textContaining(r'$', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('debt for a customer with a due date', (tester) async {
    await openSheet(tester, customer: 2);
    await tap(tester, find.text('دين'));
    expect(find.text('تاريخ الاستحقاق (اختياري)'), findsOneWidget);
    await tap(tester, _button('حفظ كدين وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('المتبقي'), findsOneWidget);
  });

  testWidgets('paid in USD: the total and the receipt in dollars', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('دولار').last);
    expect(find.textContaining(r'$135.00', findRichText: true), findsWidgets);
    await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
    expect(find.textContaining(r'$135.00'), findsWidgets);
  });

  testWidgets('cash or bank transfer', (tester) async {
    await openSheet(tester);
    expect(find.text('نقداً'), findsOneWidget);
    await tap(tester, find.text('تحويل بنكي'));
    await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
  });

  testWidgets('offline: the message; nothing is sent again by itself', (
    tester,
  ) async {
    final app = await openSheet(tester);
    app.sales.offline = true;
    await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
    expect(
      find.text('لا يوجد اتصال بالإنترنت. تحقّق من الشبكة ثم حاول مرة أخرى.'),
      findsOneWidget,
    );
    expect(find.byType(ReceiptScreen), findsNothing);
    app.sales.offline = false;
    final kept = app.drafts.read(workerId.value)!;
    expect((await app.sales.draft(kept)).dataOrNull?.isDraft, isTrue);
  });

  testWidgets('the server refuses a paid amount over the total', (
    tester,
  ) async {
    await openSheet(tester, customer: 2);
    await tap(tester, find.text('جزئي'));
    await typePaid(tester, '99,999,999');
    await tap(tester, _button('حفظ بدفعة جزئية وطباعة'));
    expect(find.byType(ReceiptScreen), findsNothing);
    expect(find.textContaining('المبلغ'), findsWidgets);
  });

  testWidgets(
    'a lowered price prints only the server amounts (no list total)',
    (tester) async {
      await pumpSaleApp(tester, token: adminToken);
      await seedSale(tester, items: [(1, 2)]);
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).last, '600000');
      await tester.tap(find.text('اعتماد السعر'));
      await settle(tester);
      await tap(tester, _button('حفظ وطباعة'));
      await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
      // v12: admins get no list prices, so nothing "before the discount".
      expect(find.textContaining('قبل الخصم'), findsNothing);
      expect(
        find.textContaining('1,200,000', findRichText: true),
        findsWidgets,
      );
      expect(find.textContaining('معدّل'), findsNothing);
    },
  );

  testWidgets('"فاتورة جديدة" on the receipt opens a new draft', (
    tester,
  ) async {
    final app = await openSheet(tester);
    await tap(tester, _button('حفظ مدفوعة كاملة وطباعة'));
    await tap(tester, _button('فاتورة جديدة'));
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    expect(app.drafts.read(workerId.value), isNotNull);
  });

  testWidgets('a receipt link without its invoice shows the empty state', (
    tester,
  ) async {
    await pumpSaleApp(tester);
    appRouter(tester).go('/invoices/5/receipt');
    await settle(tester);
    expect(find.text('لا توجد فاتورة لعرضها'), findsOneWidget);
  });
}
