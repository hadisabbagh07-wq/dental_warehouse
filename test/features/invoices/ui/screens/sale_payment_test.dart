import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/customer_picker_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_sheet_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, appRouter, settle, workerToken;
import '../../../../helpers/print_fakes.dart';
import '../../../../helpers/sale_app.dart';

Finder _button(String label) => find.widgetWithText(AppButton, label);

/// A button of the payment sheet: the sale under it has "حفظ وطباعة" too.
Finder _save(String label) => find.descendant(
  of: find.byType(PaymentSheetWidget),
  matching: _button(label),
);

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

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<AppButton>(_save(label)).onPressed != null;

  testWidgets('full payment: the server total, then the receipt', (
    tester,
  ) async {
    final app = await openSheet(tester);
    // Walk-in, first price: 2 × 5,990 + 5,990 = 17,970 SYP.
    expect(find.textContaining('17,970', findRichText: true), findsWidgets);
    await tap(tester, _save('حفظ وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('مبيعات'), findsOneWidget);
    expect(find.text('الباقي'), findsNothing);
    // The sale is done: no draft id is kept any more.
    expect(app.drafts.read(workerId.value), isNull);
  });

  testWidgets('the draft expired while paying: the sheet closes and the sale '
      'says so', (tester) async {
    final app = await openSheet(tester);
    await app.sales.cancel(app.drafts.read(workerId.value)!);
    await tap(tester, _save('حفظ وطباعة'));
    expect(find.byType(PaymentSheetWidget), findsNothing);
    expect(find.byType(ReceiptScreen), findsNothing);
    expect(find.text('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
  });

  testWidgets('the draft expired while changing the customer: the sheet '
      'closes too', (tester) async {
    final app = await openSheet(tester);
    await app.sales.cancel(app.drafts.read(workerId.value)!);
    await saleCubit(tester).setCustomer(fakeCustomers.first);
    await settle(tester);
    expect(find.byType(PaymentSheetWidget), findsNothing);
    expect(find.text('انتهت صلاحية هذه الفاتورة'), findsOneWidget);
  });

  testWidgets('only "مدفوعة" or "دين": no partial payment, no paid amount', (
    tester,
  ) async {
    await openSheet(tester);
    expect(find.text('مدفوعة'), findsOneWidget);
    expect(find.text('دين'), findsOneWidget);
    expect(find.text('جزئي'), findsNothing);
    expect(find.text('كامل'), findsNothing);
    expect(find.widgetWithText(AppTextField, 'المبلغ المدفوع'), findsNothing);
  });

  testWidgets('debt on a walk-in sale opens the customer picker at once', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('دين'));
    expect(find.byType(CustomerPickerSheetWidget), findsOneWidget);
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
    expect(enabled(tester, 'حفظ وطباعة'), isTrue);
    await tap(tester, _save('حفظ وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('الباقي'), findsOneWidget);
    // The debt prints in USD (server amount).
    expect(
      find.descendant(
        of: find
            .ancestor(of: find.text('الباقي'), matching: find.byType(Row))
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
    await tap(tester, _save('حفظ وطباعة'));
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('الباقي'), findsOneWidget);
  });

  testWidgets('paid in USD: the total and the receipt in dollars', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('دولار').last);
    expect(find.textContaining(r'$135.00', findRichText: true), findsWidgets);
    await tap(tester, _save('حفظ وطباعة'));
    expect(find.textContaining(r'$135.00'), findsWidgets);
  });

  testWidgets('debt closed without a customer: says so, cannot save', (
    tester,
  ) async {
    await openSheet(tester);
    await tap(tester, find.text('دين'));
    Navigator.of(tester.element(find.byType(CustomerPickerSheetWidget))).pop();
    await settle(tester);
    expect(find.text('اختر زبوناً ليُسجَّل الدين عليه.'), findsOneWidget);
    expect(enabled(tester, 'حفظ وطباعة'), isFalse);
  });

  testWidgets('no payment method to choose: the sale is paid in cash', (
    tester,
  ) async {
    final app = await openSheet(tester);
    final id = app.drafts.read(workerId.value)!;
    for (final text in ['وسيلة الدفع', 'نقداً', 'بطاقة', 'تحويل بنكي']) {
      expect(find.text(text), findsNothing);
    }
    expect(_button('اختيار زبون'), findsOneWidget);
    await tap(tester, _save('حفظ وطباعة'));
    final sold = (await app.sales.invoice(id)).dataOrNull!;
    expect(sold.payments.single.method, PaymentMethod.cash);
  });

  testWidgets('three full-width buttons, one under the other', (tester) async {
    await openSheet(tester);
    final boxes = [
      for (final label in ['حفظ وطباعة', 'حفظ وطباعة نسختين', 'حفظ فقط'])
        tester.getRect(_save(label)),
    ];
    expect(boxes[0].bottom, lessThan(boxes[1].top));
    expect(boxes[1].bottom, lessThan(boxes[2].top));
    expect(boxes.map((b) => b.width).toSet(), hasLength(1));
  });

  testWidgets('offline: the message; nothing is sent again by itself', (
    tester,
  ) async {
    final app = await openSheet(tester);
    app.sales.offline = true;
    await tap(tester, _save('حفظ وطباعة'));
    expect(
      find.text('لا يوجد اتصال بالإنترنت. تحقّق من الشبكة ثم حاول مرة أخرى.'),
      findsOneWidget,
    );
    expect(find.byType(ReceiptScreen), findsNothing);
    app.sales.offline = false;
    final kept = app.drafts.read(workerId.value)!;
    expect((await app.sales.draft(kept)).dataOrNull?.isDraft, isTrue);
  });

  testWidgets(
    'a lowered price prints only the server amounts (no list total)',
    (tester) async {
      await pumpSaleApp(tester, token: adminToken);
      await seedSale(tester, items: [(1, 2)]);
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).last, '6000');
      await tester.tap(find.text('اعتماد السعر'));
      await settle(tester);
      await tap(tester, _button('حفظ وطباعة'));
      await tap(tester, _save('حفظ وطباعة'));
      // Admins get no list prices, so nothing "before the discount".
      expect(find.textContaining('قبل الخصم'), findsNothing);
      expect(find.textContaining('12,000', findRichText: true), findsWidgets);
      expect(find.textContaining('معدّل'), findsNothing);
    },
  );

  testWidgets('"فاتورة جديدة" on the receipt opens a new draft', (
    tester,
  ) async {
    final app = await openSheet(tester);
    await tap(tester, _save('حفظ وطباعة'));
    await tap(tester, _button('فاتورة جديدة'));
    expect(find.text('الفاتورة فارغة'), findsOneWidget);
    expect(app.drafts.read(workerId.value), isNotNull);
  });

  group('no printer set', () {
    const ask =
        'لم يتم إعداد الطابعة بعد. أعدّها الآن، أو شارك الإيصال كملف PDF.';

    Future<SaleApp> receipt(
      WidgetTester tester, {
      String token = workerToken,
      bool printerSet = false,
    }) async {
      final app = await pumpSaleApp(tester, token: token);
      if (printerSet) {
        await app.harness.printerStore.save(
          const PrinterSettings(usb: counterPrinter),
        );
      }
      await seedSale(tester, items: [(1, 1)]);
      await tap(tester, _button('حفظ وطباعة'));
      await tap(tester, _save('حفظ وطباعة'));
      return app;
    }

    for (final (role, token) in [
      ('worker', workerToken),
      ('admin', adminToken),
    ]) {
      testWidgets('a $role is told so, and shares a PDF', (tester) async {
        final app = await receipt(tester, token: token);
        expect(find.text(ask), findsOneWidget);
        expect(_button('طباعة'), findsNothing);
        await tap(tester, _button('مشاركة PDF'));
        final job = app.harness.pdf.jobs.single as InvoicePrintJob;
        expect(job.invoice.items, hasLength(1));
        expect(app.harness.printer.jobs, isEmpty);
      });

      testWidgets('a $role sets it up from the receipt, and comes back to it', (
        tester,
      ) async {
        final app = await receipt(tester, token: token);
        app.harness.usb.plugged.add(counterPrinter);
        await tap(tester, _button('إعداد الطابعة'));
        await tap(tester, find.text('USB Printing Support'));
        expect(app.harness.printerStore.read().usb, counterPrinter);
        appRouter(tester).pop();
        await settle(tester);
        expect(find.byType(ReceiptScreen), findsOneWidget);
        expect(find.text(ask), findsNothing);
        expect(_button('إعداد الطابعة'), findsNothing);
        expect(_button('طباعة'), findsOneWidget);
      });
    }

    testWidgets(
      '"حفظ وطباعة نسختين", then the printer is set up: it still prints two',
      (tester) async {
        final app = await openSheet(tester);
        await tap(tester, _save('حفظ وطباعة نسختين'));
        app.harness.usb.plugged.add(counterPrinter);
        await tap(tester, _button('إعداد الطابعة'));
        await tap(tester, find.text('USB Printing Support'));
        appRouter(tester).pop();
        await settle(tester);
        await tap(tester, _button('طباعة نسختين'));
        expect(app.harness.printer.jobs, hasLength(2));
      },
    );

    testWidgets('a PDF that could not be shared: says so, with a retry', (
      tester,
    ) async {
      final app = await receipt(tester);
      app.harness.pdf.result = const PrintFailed(PrintFailure.unknown);
      await tap(tester, _button('مشاركة PDF'));
      expect(find.textContaining('تعذرت مشاركة ملف PDF'), findsOneWidget);
      app.harness.pdf.result = const PrintDone();
      await tap(tester, find.text('إعادة المحاولة'));
      expect(find.textContaining('تعذرت مشاركة ملف PDF'), findsNothing);
      expect(app.harness.pdf.jobs, hasLength(2));
    });

    testWidgets('not shown once a printer is set', (tester) async {
      await receipt(tester, printerSet: true);
      expect(find.text(ask), findsNothing);
      expect(_button('مشاركة PDF'), findsOneWidget);
    });
  });

  group('a printer is set', () {
    Future<SaleApp> sheet(WidgetTester tester) async {
      final app = await openSheet(tester);
      await app.harness.printerStore.save(
        const PrinterSettings(usb: counterPrinter),
      );
      return app;
    }

    testWidgets('"حفظ وطباعة": one copy', (tester) async {
      final app = await sheet(tester);
      await tap(tester, _save('حفظ وطباعة'));
      final job = app.harness.printer.jobs.single as InvoicePrintJob;
      expect(job.tookCash, isTrue);
      expect(job.invoice.isDraft, isFalse);
      expect(find.text('أُرسل الإيصال إلى الطابعة'), findsOneWidget);
      // Another copy is one tap away.
      await tap(tester, _button('إعادة الطباعة'));
      expect(app.harness.printer.jobs, hasLength(2));
      expect(app.harness.printer.jobs.last.tookCash, isFalse);
    });

    testWidgets(
      '"حفظ وطباعة نسختين": two copies of the same invoice, saved once',
      (tester) async {
        final app = await sheet(tester);
        await tap(tester, _save('حفظ وطباعة نسختين'));
        final jobs = app.harness.printer.jobs.cast<InvoicePrintJob>();
        expect(jobs, hasLength(2));
        expect(jobs.last.invoice, same(jobs.first.invoice));
        expect(jobs.last.currency, jobs.first.currency);
        expect(jobs.map((j) => j.tookCash), [isTrue, isFalse]);
        expect(app.sales.finalizeCalls, 1);
      },
    );

    testWidgets('"حفظ وطباعة نسختين" with a debt', (tester) async {
      final app = await openSheet(tester, customer: 2);
      await app.harness.printerStore.save(
        const PrinterSettings(usb: counterPrinter),
      );
      await tap(tester, find.text('دين'));
      await tap(tester, _save('حفظ وطباعة نسختين'));
      expect(app.harness.printer.jobs, hasLength(2));
    });

    testWidgets('"حفظ فقط" saves and prints nothing until asked', (
      tester,
    ) async {
      final app = await sheet(tester);
      await tap(tester, _save('حفظ فقط'));
      expect(find.byType(ReceiptScreen), findsOneWidget);
      expect(app.drafts.read(workerId.value), isNull);
      expect(app.harness.printer.jobs, isEmpty);
      await tap(tester, _button('طباعة'));
      expect(app.harness.printer.jobs, hasLength(1));
    });

    testWidgets('the second copy fails: says so, prints only that one again, '
        'and never saves the sale again', (tester) async {
      final app = await sheet(tester);
      app.harness.printer.next.addAll(const [
        PrintDone(),
        PrintFailed(PrintFailure.outOfPaper),
      ]);
      await tap(tester, _save('حفظ وطباعة نسختين'));
      expect(
        find.text(
          'الفاتورة محفوظة. طُبعت نسخة واحدة فقط. '
          'انتهى ورق الطابعة. ضع لفة جديدة ثم أعد المحاولة.',
        ),
        findsOneWidget,
      );
      expect(_button('إعادة المحاولة'), findsNothing);
      await tap(tester, _button('طباعة النسخة الثانية'));
      expect(app.harness.printer.jobs, hasLength(3));
      expect(find.textContaining('طُبعت نسخة واحدة فقط'), findsNothing);
      expect(_button('طباعة النسخة الثانية'), findsNothing);
      expect(app.sales.finalizeCalls, 1);
    });

    testWidgets('the first copy fails: a retry prints both', (tester) async {
      final app = await sheet(tester);
      app.harness.printer.next.add(
        const PrintFailed(PrintFailure.printerNotFound),
      );
      await tap(tester, _save('حفظ وطباعة نسختين'));
      expect(app.harness.printer.jobs, hasLength(1));
      await tap(tester, _button('إعادة المحاولة'));
      expect(app.harness.printer.jobs, hasLength(3));
      expect(app.sales.finalizeCalls, 1);
    });

    testWidgets('a failed print: the invoice is saved, why it failed, try '
        'again or share; nothing is sold twice', (tester) async {
      final app = await sheet(tester);
      app.harness.printer.result = const PrintFailed(PrintFailure.outOfPaper);
      await tap(tester, _save('حفظ وطباعة'));
      expect(
        find.text(
          'الفاتورة محفوظة. انتهى ورق الطابعة. ضع لفة جديدة ثم أعد المحاولة.',
        ),
        findsOneWidget,
      );
      final sold = (app.harness.printer.jobs.single as InvoicePrintJob).invoice;
      await tap(tester, _button('مشاركة PDF'));
      expect(app.harness.pdf.jobs, hasLength(1));
      app.harness.printer.result = const PrintDone();
      await tap(tester, _button('إعادة المحاولة'));
      expect(find.textContaining('الفاتورة محفوظة.'), findsNothing);
      final again = app.harness.printer.jobs.last as InvoicePrintJob;
      expect(again.invoice.id, sold.id);
      expect((await app.sales.invoice(sold.id)).dataOrNull!.isDraft, isFalse);
    });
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
