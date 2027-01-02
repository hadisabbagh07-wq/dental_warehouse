import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/money_field.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/print_result.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/payment_receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/receipt_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/customers_app.dart'
    show adminToken, settle, workerToken;
import '../../../../helpers/invoices_app.dart';
import '../../../../helpers/print_fakes.dart';

Finder _button(String label) => find.widgetWithText(AppButton, label);

FakePrinter get _printer => sl<InvoicePrinter>() as FakePrinter;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _open(
  WidgetTester tester,
  int id, {
  String token = workerToken,
  bool printerSet = true,
}) async {
  await pumpInvoicesApp(
    tester,
    token: token,
    location: '/invoices/$id',
    push: true,
  );
  if (printerSet) {
    await sl<PrinterSettingsStore>().save(
      const PrinterSettings(usb: counterPrinter),
    );
  }
}

/// "إعادة الطباعة", then how many copies.
Future<void> _reprint(WidgetTester tester, [String copies = 'طباعة']) async {
  await _tap(tester, _button('إعادة الطباعة'));
  await _tap(tester, _button(copies));
}

/// "إعادة الطباعة" from an invoice, and the receipt of a debt payment.
void main() {
  for (final (role, token, id) in [
    ('a worker, their own invoice', workerToken, 502),
    ("an admin, another seller's invoice", adminToken, 501),
  ]) {
    testWidgets('$role: prints again, without the cash drawer', (tester) async {
      await _open(tester, id, token: token);
      await _reprint(tester);
      expect(find.byType(ReceiptScreen), findsOneWidget);
      final job = _printer.jobs.single as InvoicePrintJob;
      expect(job.invoice.id, id);
      expect(job.isReprint, isTrue);
      expect(job.tookCash, isFalse);
      expect(find.text('أُرسل الإيصال إلى الطابعة'), findsOneWidget);
      expect(_button('فاتورة جديدة'), findsNothing);
      await _tap(tester, _button('تم'));
      expect(find.byType(ReceiptScreen), findsNothing);
    });
  }

  testWidgets('"طباعة نسختين" prints the same invoice twice, no drawer', (
    tester,
  ) async {
    await _open(tester, 502);
    await _reprint(tester, 'طباعة نسختين');
    expect(_printer.jobs, hasLength(2));
    for (final job in _printer.jobs.cast<InvoicePrintJob>()) {
      expect(job.invoice.id, 502);
      expect(job.tookCash, isFalse);
    }
  });

  testWidgets('closing the question prints nothing', (tester) async {
    await _open(tester, 502);
    await _tap(tester, _button('إعادة الطباعة'));
    await _tap(tester, find.byTooltip('إغلاق'));
    expect(find.byType(ReceiptScreen), findsNothing);
    expect(_printer.jobs, isEmpty);
  });

  testWidgets('a reprint whose second copy fails offers only that one', (
    tester,
  ) async {
    await _open(tester, 502);
    _printer.next.addAll(const [
      PrintDone(),
      PrintFailed(PrintFailure.coverOpen),
    ]);
    await _reprint(tester, 'طباعة نسختين');
    expect(
      find.text(
        'طُبعت نسخة واحدة فقط. غطاء الطابعة مفتوح. أغلقه ثم أعد المحاولة.',
      ),
      findsOneWidget,
    );
    await _tap(tester, _button('طباعة النسخة الثانية'));
    expect(_printer.jobs, hasLength(3));
    expect(find.textContaining('طُبعت نسخة واحدة فقط'), findsNothing);
  });

  testWidgets('an invoice with a debt left prints in dollars', (tester) async {
    await _open(tester, 498);
    await _reprint(tester);
    expect((_printer.jobs.single as InvoicePrintJob).currency, Currency.usd);
    expect(find.text('الباقي'), findsOneWidget);
  });

  testWidgets('a replaced invoice names the new one and owes nothing', (
    tester,
  ) async {
    await _open(tester, 494);
    await _reprint(tester);
    expect(find.text('الباقي'), findsNothing);
    expect(find.textContaining('استُبدلت بالفاتورة'), findsOneWidget);
  });

  testWidgets('a cancelled invoice has no receipt', (tester) async {
    await _open(tester, 496);
    expect(_button('إعادة الطباعة'), findsNothing);
  });

  testWidgets('no printer: the receipt offers to set it up', (tester) async {
    await _open(tester, 502, printerSet: false);
    await _reprint(tester);
    expect(_printer.jobs, isEmpty);
    expect(_button('إعداد الطابعة'), findsOneWidget);
    expect(_button('مشاركة PDF'), findsOneWidget);
  });

  testWidgets('a reprint that fails says why, and tries again', (tester) async {
    await _open(tester, 502);
    _printer.result = const PrintFailed(PrintFailure.coverOpen);
    await _reprint(tester);
    expect(
      find.text('غطاء الطابعة مفتوح. أغلقه ثم أعد المحاولة.'),
      findsOneWidget,
    );
    await _tap(tester, _button('إعادة المحاولة'));
    expect(_printer.jobs, hasLength(2));
  });

  group('debt payment', () {
    Future<void> pay(WidgetTester tester) async {
      await _tap(tester, _button('تسديد دين'));
      await tester.enterText(find.byType(MoneyField), '5000');
      await settle(tester);
      await _tap(tester, _button('تسجيل الدفعة').last);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: _button('تسجيل الدفعة'),
        ),
      );
    }

    testWidgets('prints who paid, how much and what is left', (tester) async {
      await _open(tester, 498, token: adminToken);
      await pay(tester);
      expect(find.byType(PaymentReceiptScreen), findsOneWidget);
      final job = _printer.jobs.single as PaymentPrintJob;
      expect(job.payment.amount.toDecimalString(), '5000');
      expect(job.customerName, isNotNull);
      expect(find.text('السيد: ${job.customerName}'), findsOneWidget);
      expect(find.text(r'$97.41'), findsOneWidget);
    });

    testWidgets('a failed print: the payment is saved and not sent again', (
      tester,
    ) async {
      await _open(tester, 498, token: adminToken);
      _printer.result = const PrintFailed(PrintFailure.printerNotFound);
      await pay(tester);
      expect(find.textContaining('الدفعة محفوظة.'), findsOneWidget);
      _printer.result = const PrintDone();
      await _tap(tester, _button('إعادة المحاولة'));
      expect(find.textContaining('الدفعة محفوظة.'), findsNothing);
      await _tap(tester, _button('تم'));
      expect(find.text('12,970 ل.س'), findsWidgets);
    });
  });
}
