import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';

final _paid =
    apiData('08_invoice_sale_flow/11_finalize_full_syp__success_200')!
        as Map<String, Object?>;

InvoiceModel _invoice({String method = 'cash', bool voided = false}) {
  final payment =
      (_paid['payments']! as List<Object?>).first! as Map<String, Object?>;
  return InvoiceModel.fromJson({
    ..._paid,
    'payments': [
      {...payment, 'method': method, 'is_voided': voided},
    ],
  });
}

PaymentModel _payment(String method) => PaymentModel.fromJson({
  'id': 1,
  'currency': 'usd',
  'amount': 5,
  'value': const {'usd': 5, 'syp': 665},
  'exchange_rate': 133,
  'method': method,
});

void main() {
  bool sale(InvoiceModel invoice, {bool isReprint = false}) => InvoicePrintJob(
    invoice: invoice,
    currency: Currency.syp,
    isReprint: isReprint,
  ).tookCash;

  test('a cash sale took cash', () => expect(sale(_invoice()), isTrue));

  test('a reprint of the same sale did not', () {
    expect(sale(_invoice(), isReprint: true), isFalse);
  });

  test('a card, bank or voided payment did not', () {
    expect(sale(_invoice(method: 'card')), isFalse);
    expect(sale(_invoice(method: 'bank_transfer')), isFalse);
    expect(sale(_invoice(voided: true)), isFalse);
  });

  test('a debt sale has no payment, so no cash', () {
    final debt = InvoiceModel.fromJson({
      ..._paid,
      'payments': const <Object?>[],
    });
    expect(sale(debt), isFalse);
  });

  test('a debt payment took cash only when it was in cash', () {
    bool paid(String method) =>
        PaymentPrintJob(payment: _payment(method), invoice: null).tookCash;
    expect(paid('cash'), isTrue);
    expect(paid('card'), isFalse);
  });

  test('printing again never opens the drawer', () {
    final sold = InvoicePrintJob(invoice: _invoice(), currency: Currency.syp);
    expect(sold.asReprint().tookCash, isFalse);
    final paid = PaymentPrintJob(
      payment: _payment('cash'),
      invoice: null,
      customerName: 'د. ليلى',
    ).asReprint();
    expect(paid.tookCash, isFalse);
    expect(paid.customerName, 'د. ليلى');
    expect(const TestPagePrintJob().asReprint(), const TestPagePrintJob());
  });

  test('a test page never opens the drawer', () {
    expect(const TestPagePrintJob().tookCash, isFalse);
  });
}
