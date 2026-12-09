import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/sale_app.dart';
import '../../../../helpers/sale_drafts.dart';

const _a3 = 'كومبوزيت ضوئي فيلتك Z350 XT لون A3';

/// Counts the saves that reach the server.
final class _CountingCreator implements InvoiceCreator {
  new(this.inner);

  final InvoiceCreator inner;
  int calls = 0;

  @override
  Future<ApiResult<SaleInvoiceModel>> createSale(
    NewSaleModel sale, {
    required String idempotencyKey,
  }) {
    calls++;
    return inner.createSale(sale, idempotencyKey: idempotencyKey);
  }
}

Finder _confirm(String label) => find.widgetWithText(AppButton, label);

void main() {
  Future<SaleApp> openSheet(
    WidgetTester tester, {
    String token = workerToken,
    bool admin = false,
    SaleDraftModelArgs? draft,
    void Function(SaleApp app)? setup,
  }) async {
    final app = await pumpSaleApp(
      tester,
      token: admin ? adminToken : token,
      draft: draft?.call() ?? savedDraft(),
      setup: setup,
    );
    await tester.tap(find.widgetWithText(AppButton, 'حفظ وطباعة'));
    await settle(tester);
    return app;
  }

  Future<void> tapConfirm(WidgetTester tester, String label) async {
    await tester.tap(_confirm(label));
    await settle(tester);
  }

  Future<void> choosePayment(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await settle(tester);
  }

  AppButton button(WidgetTester tester, String label) =>
      tester.widget<AppButton>(_confirm(label));

  Finder paidField() => find.descendant(
    of: find.widgetWithText(AppTextField, 'المبلغ المدفوع'),
    matching: find.byType(EditableText),
  );

  testWidgets('cash: saves, clears the draft and shows the receipt', (
    tester,
  ) async {
    final app = await openSheet(tester);
    expect(find.text('الدفع'), findsOneWidget);
    expect(find.text('زبون نقدي'), findsWidgets);
    await tapConfirm(tester, 'حفظ نقداً وطباعة');

    expect(find.text('الإيصال'), findsOneWidget);
    expect(find.text('فاتورة رقم S-000501'), findsOneWidget);
    expect(find.text('سامر الخطيب'), findsOneWidget);
    expect(app.drafts.read(workerId), isNull);
    expect(app.catalog.peek(const ProductId(2))!.stockQuantity, 0);
    final print = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'طباعة'),
    );
    expect(print.onPressed, isNull, reason: 'printing arrives in Phase 6');
  });

  testWidgets('a double tap on save makes one invoice', (tester) async {
    late _CountingCreator counting;
    await openSheet(
      tester,
      setup: (app) => sl.registerSingleton<InvoiceCreator>(
        counting = _CountingCreator(app.invoices),
      ),
    );
    await tester.tap(_confirm('حفظ نقداً وطباعة'));
    await tester.tap(_confirm('حفظ نقداً وطباعة'), warnIfMissed: false);
    await settle(tester);
    expect(counting.calls, 1);
    expect(find.text('فاتورة رقم S-000501'), findsOneWidget);
  });

  testWidgets('credit needs a customer, picked from the list', (tester) async {
    await openSheet(tester);
    await choosePayment(tester, 'دين');
    expect(find.text('اختر زبوناً ليُسجَّل الدين عليه.'), findsOneWidget);
    expect(button(tester, 'حفظ كدين وطباعة').onPressed, isNull);

    await tester.tap(find.text('اختيار زبون'));
    await settle(tester);
    expect(find.text('اختيار زبون'), findsWidgets);
    await tester.tap(find.text('د. ليلى حداد'));
    await settle(tester);

    expect(find.text('اختر زبوناً ليُسجَّل الدين عليه.'), findsNothing);
    expect(find.text('د. ليلى حداد'), findsWidgets);
    expect(find.text('يُضاف إلى دين الزبون'), findsOneWidget);
    expect(button(tester, 'حفظ كدين وطباعة').onPressed, isNotNull);
  });

  testWidgets('"إضافة زبون" returns the new customer to the sale (D7)', (
    tester,
  ) async {
    final app = await openSheet(tester);
    await choosePayment(tester, 'دين');
    await tester.tap(find.text('إضافة زبون'));
    await settle(tester);
    Finder field(String label) => find.descendant(
      of: find.widgetWithText(AppTextField, label),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field('اسم الزبون'), 'عيادة الأمل');
    await tester.tap(find.text('عيادة'));
    await settle(tester);
    await tester.enterText(field('الهاتف'), '0944 111 222');
    await settle(tester);
    // Pinned to the form's list: the name field scrolls out of the tree.
    final form = find.byWidget(
      tester.widget(
        find
            .ancestor(
              of: field('اسم الزبون'),
              matching: find.byType(Scrollable),
            )
            .last,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('حفظ الزبون'),
      200,
      scrollable: form,
    );
    await tester.drag(form, const Offset(0, -200));
    await tester.pump();
    await tester.tap(find.text('حفظ الزبون'));
    await settle(tester);

    expect(find.text('الدفع'), findsOneWidget, reason: 'back on the sheet');
    expect(find.text('عيادة الأمل'), findsWidgets);
    expect(app.drafts.read(workerId)!.customer?.name, 'عيادة الأمل');
    expect(button(tester, 'حفظ كدين وطباعة').onPressed, isNotNull);
  });

  testWidgets('partial: the amount must be above zero and below the total', (
    tester,
  ) async {
    await openSheet(tester, draft: () => savedDraft(customer: laila));
    await choosePayment(tester, 'جزئي');
    await tester.enterText(paidField(), '0');
    await settle(tester);
    expect(find.text('أدخل مبلغاً أكبر من صفر.'), findsOneWidget);
    expect(button(tester, 'حفظ بدفعة جزئية وطباعة').onPressed, isNull);

    await tester.enterText(paidField(), '99999999');
    await settle(tester);
    expect(
      find.text('المبلغ يغطي الإجمالي كاملاً. اختر «نقدي».'),
      findsOneWidget,
    );

    await tester.enterText(paidField(), '100000');
    await settle(tester);
    expect(find.text('المدفوع الآن'), findsOneWidget);
    expect(find.text('يُضاف إلى دين الزبون'), findsOneWidget);
    await tapConfirm(tester, 'حفظ بدفعة جزئية وطباعة');
    expect(find.text('الباقي على الحساب'), findsOneWidget);
    expect(find.textContaining('100,000'), findsWidgets);
  });

  group('credit warning', () {
    SaleDraftModelArgs usd() =>
        () => savedDraft(currency: Currency.usd, customer: laila);

    testWidgets('a Worker sees the warning without figures', (tester) async {
      await openSheet(tester, draft: usd());
      await choosePayment(tester, 'دين');
      expect(find.textContaining('تتجاوز حد الدين المسموح'), findsOneWidget);
      expect(find.textContaining('الحد '), findsNothing);
      expect(
        button(tester, 'حفظ كدين وطباعة').onPressed,
        isNotNull,
        reason: 'a warning, never a block',
      );
    });

    testWidgets('an Admin also sees the limit and the amount over', (
      tester,
    ) async {
      await openSheet(tester, admin: true, draft: usd());
      await choosePayment(tester, 'دين');
      expect(find.textContaining(r'$800.00'), findsOneWidget);
    });
  });

  group('save errors keep the draft and the sheet', () {
    testWidgets('stock taken meanwhile: the line is named and marked', (
      tester,
    ) async {
      final app = await openSheet(tester);
      app.catalog.takeStock(const ProductId(2), 3);
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.textContaining('عدّل الأصناف المعلَّمة'), findsOneWidget);
      expect(find.text('$_a3: الكمية أكثر من المتوفر الآن'), findsOneWidget);
      expect(app.drafts.read(workerId), isNotNull);

      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      expect(find.text('الدفع'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('الكمية أكثر من المتوفر الآن'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('الكمية أكثر من المتوفر الآن'), findsOneWidget);
    });

    testWidgets('a Worker below cost: refused by the server', (tester) async {
      await openSheet(
        tester,
        draft: () => savedDraft(
          lines: [draftLine(1, quantity: 2, price: const Money.syp(400000))],
        ),
      );
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.textContaining(': السعر أقل من المسموح'), findsOneWidget);
      expect(find.text('الإيصال'), findsNothing);
    });

    testWidgets('rate changed: update the prices, then save (D3)', (
      tester,
    ) async {
      final app = await openSheet(tester);
      app.invoices.serverRate = 13500;
      app.rate.sypPerUsd = 13500;
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.textContaining('تغيّر سعر الصرف'), findsOneWidget);

      await tester.tap(find.text('تحديث الأسعار بسعر الصرف الجديد'));
      await settle(tester);
      expect(find.textContaining('تغيّر سعر الصرف'), findsNothing);
      expect(find.textContaining('13,500'), findsWidgets);
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.text('فاتورة رقم S-000501'), findsOneWidget);
    });

    testWidgets('offline: the banner; saving again works once back', (
      tester,
    ) async {
      final app = await openSheet(tester);
      app.invoices.offline = true;
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.textContaining('لا يوجد اتصال'), findsOneWidget);
      expect(app.drafts.read(workerId), isNotNull);

      app.invoices.offline = false;
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.text('فاتورة رقم S-000501'), findsOneWidget);
    });
  });

  group('customer chip (Saleh, Phase 4a review)', () {
    testWidgets('pick a student first, then switch the tier', (tester) async {
      final app = await pumpSaleApp(tester);
      await tester.tap(find.bySemanticsLabel('الزبون: زبون نقدي'));
      await settle(tester);
      expect(find.text('اختيار زبون'), findsOneWidget, reason: 'picker title');
      await tester.tap(find.text('أحمد السيد'));
      await settle(tester);
      expect(find.text('أحمد السيد'), findsOneWidget);
      expect(
        app.drafts.read(workerId)?.customer?.name,
        'أحمد السيد',
        reason: 'the customer alone is worth keeping',
      );

      await tester.tap(find.text('طلاب'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).first, 'CMP-101');
      await settle(tester);
      await tester.tap(find.text('كومبوزيت ضوئي فيلتك Z350 XT لون A2'));
      await settle(tester);
      final draft = app.drafts.read(workerId)!;
      expect(draft.customer?.name, 'أحمد السيد');
      expect(draft.tier.name, 'student');
    });

    testWidgets('the sheet shows the customer picked on the chip', (
      tester,
    ) async {
      await pumpSaleApp(tester, draft: savedDraft());
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('الزبون: زبون نقدي'));
      await settle(tester);
      await tester.tap(find.text('د. ليلى حداد'));
      await settle(tester);
      await tester.tap(find.widgetWithText(AppButton, 'حفظ وطباعة'));
      await settle(tester);
      await choosePayment(tester, 'دين');
      expect(find.text('تغيير الزبون'), findsOneWidget);
      expect(button(tester, 'حفظ كدين وطباعة').onPressed, isNotNull);
    });

    testWidgets('"إضافة زبون" from the chip picker opens the form', (
      tester,
    ) async {
      await pumpSaleApp(tester);
      await tester.tap(find.bySemanticsLabel('الزبون: زبون نقدي'));
      await settle(tester);
      await tester.tap(find.widgetWithText(AppButton, 'إضافة زبون'));
      await settle(tester);
      expect(find.widgetWithText(AppBar, 'إضافة زبون'), findsOneWidget);
    });

    testWidgets('"زبون نقدي" in the picker clears the customer', (
      tester,
    ) async {
      final app = await pumpSaleApp(tester, draft: savedDraft(customer: laila));
      await tester.tap(find.byTooltip('إغلاق'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('الزبون: د. ليلى حداد'));
      await settle(tester);
      await tester.tap(find.text('زبون نقدي').last);
      await settle(tester);
      expect(app.drafts.read(workerId)!.customer, isNull);
    });
  });

  group('receipt lines (Saleh, Phase 4a review)', () {
    Future<void> sell(WidgetTester tester, Money a2Price) async {
      await openSheet(
        tester,
        draft: () =>
            savedDraft(lines: [draftLine(1, quantity: 2, price: a2Price)]),
      );
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      expect(find.text('الإيصال'), findsOneWidget);
    }

    testWidgets('a lowered price prints as a discount under the item', (
      tester,
    ) async {
      await sell(tester, const Money.syp(560000));
      expect(find.text('2 × 585,000 ل.س'), findsOneWidget);
      expect(find.text('خصم 50,000 ل.س'), findsOneWidget);
      expect(find.textContaining('معدّل'), findsNothing);
      expect(find.textContaining('الأصلي'), findsNothing);
    });

    testWidgets('a raised price prints only the final price', (tester) async {
      await sell(tester, const Money.syp(600000));
      expect(find.text('2 × 600,000 ل.س'), findsOneWidget);
      expect(find.textContaining('خصم'), findsNothing);
      expect(find.textContaining('585,000'), findsNothing);
      expect(find.textContaining('معدّل'), findsNothing);
    });
  });

  group('receipt', () {
    testWidgets('"فاتورة جديدة" opens an empty sale', (tester) async {
      await openSheet(tester);
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      await tester.tap(find.text('فاتورة جديدة'));
      await settle(tester);
      expect(find.text('الفاتورة فارغة'), findsOneWidget);
    });

    testWidgets('"تم" goes back home', (tester) async {
      await openSheet(tester);
      await tapConfirm(tester, 'حفظ نقداً وطباعة');
      await tester.tap(find.text('تم'));
      await settle(tester);
      expect(find.text('الإيصال'), findsNothing);
      expect(find.text('الدفع'), findsNothing);
    });

    testWidgets('opened without its invoice: an empty state', (tester) async {
      await pumpSaleApp(tester);
      appRouter(tester).go('/invoices/7/receipt');
      await settle(tester);
      expect(find.text('لا توجد فاتورة لعرضها'), findsOneWidget);
    });
  });
}

typedef SaleDraftModelArgs = SaleDraftModel Function();
