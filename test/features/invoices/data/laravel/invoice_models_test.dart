import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/api_fixtures.dart';

const _sale = '07_invoice_sale_flow';
const _returns = '08_returns_new_invoice';
const _debts = '09_payments_debts';

Map<String, Object?> _data(String name) =>
    apiData(name)! as Map<String, Object?>;

MoneyValue _usd(String text) => MoneyValue.parse(text, Currency.usd);
MoneyValue _syp(String text) => MoneyValue.parse(text, Currency.syp);

bool _isInvoice(Object? data) =>
    data is Map && data.containsKey('invoice_number') && data['totals'] != null;

void main() {
  group('every invoice in the collection parses', () {
    final fixtures = [
      for (final folder in const [_sale, _returns, _debts])
        ...allApiFixtures(folder: folder),
      ...allApiFixtures(folder: '10_settle_debt_new_invoice'),
    ].where((f) => f.status < 300).toList();

    for (final f in fixtures) {
      final data = f.response['data'];
      if (_isInvoice(data)) {
        test(f.name, () {
          final invoice = InvoiceModel.fromJson(data! as Map<String, Object?>);
          expect(invoice.invoiceNumber, startsWith('INV-'));
          expect(InvoiceModel.fromJson(invoice.toJson()).id, invoice.id);
        });
      }
    }
  });

  test('a draft: status, tier, customer, lines and totals as sent', () {
    final draft = InvoiceModel.fromJson(
      _data('$_sale/2_add_product__success_201'),
    );
    expect(draft.status, InvoiceStatus.draft);
    expect(draft.isDraft, isTrue);
    expect(draft.statusLabel, 'مسودة');
    expect(draft.priceTier, PricingTier.pharmacist);
    expect(draft.exchangeRate, _syp('133'));
    expect(draft.customer?.shopName, 'صيدلية الحياة الجديدة');
    expect(draft.seller?.name, 'سامر (وركر)');
    expect(draft.totals.adjusted.syp, _syp('558'));
    expect(draft.payment.status, PaymentStatus.unpaid);
    expect(draft.returns.deadline, isNull);
    expect(draft.returns.isWindowOpen, isFalse);
    final line = draft.items.single;
    expect(line.quantity, 3);
    expect(line.realUnitPrice.usd, _usd('1.4'));
    expect(line.isPriceEdited, isFalse);
  });

  test('an edited price shows on its line', () {
    final invoice = InvoiceModel.fromJson(
      _data('$_sale/8_adjust_prices_admin__success_200'),
    );
    expect(invoice.items.where((i) => i.isPriceEdited), isNotEmpty);
  });

  test('a final invoice: payments, window and 4-decimal USD', () {
    final invoice = InvoiceModel.fromJson(
      _data('$_sale/9_finalize_full_syp__success_200'),
    );
    expect(invoice.status, InvoiceStatus.finalized);
    expect(invoice.payment.status, PaymentStatus.paid);
    expect(invoice.returns.isWindowOpen, isTrue);
    expect(invoice.returns.deadline, isNotNull);
    expect(invoice.payments, isNotEmpty);
    expect(invoice.payments.first.currency, MoneyCurrency.syp);
    expect(invoice.payments.first.method, PaymentMethod.cash);
  });

  test('a replaced invoice points to its replacement and back', () {
    final old = InvoiceModel.fromJson(
      _data('$_returns/show_old_invoice_replaced__success_200'),
    );
    expect(old.status, InvoiceStatus.replaced);
    expect(old.reissue.replacedBy, isNotNull);
    final fresh = InvoiceModel.fromJson(
      _data('$_returns/3_issue_the_new_invoice__success_201'),
    );
    expect(fresh.reissue.reason, ReissueReason.returned);
    expect(fresh.reissue.replaces?.id, old.id);
  });

  test('unknown status values fall back to the labels', () {
    final json = _data('$_sale/2_add_product__success_201');
    final invoice = InvoiceModel.fromJson({
      ...json,
      'status': 'archived',
      'payment': {
        ...json['payment']! as Map<String, Object?>,
        'status': 'written_off',
      },
      'reissue': const {'reason': 'merge', 'reason_label': 'دمج'},
    });
    expect(invoice.status, InvoiceStatus.unknown);
    expect(invoice.payment.status, PaymentStatus.unknown);
    expect(invoice.reissue.reason, ReissueReason.unknown);
    expect(invoice.reissue.reasonLabel, 'دمج');
  });

  test('a list row has no lines and no payments', () {
    final page = PageData<InvoiceModel>.fromJson(
      _data('$_sale/list_invoices__success_200'),
      (j) => InvoiceModel.fromJson(j! as Map<String, Object?>),
    );
    expect(page.items, isNotEmpty);
    expect(page.items.first.items, isEmpty);
    expect(page.pagination.perPage, 15);
  });

  test('tapping an item: the deferred return and the invoice', () {
    final tap = ReturnTapModel.fromJson(
      _data('$_returns/2_tap_item_to_return__success_201'),
    );
    expect(tap.returned.deferred, isTrue);
    expect(tap.returned.returnNumber, 'RET-202612-00002');
    expect(tap.returned.items.single.quantity, 1);
    expect(tap.returned.settlement.refund.amount, isNull);
    expect(tap.invoice.payment.status, PaymentStatus.partial);
    expect(tap.invoice.payment.paid.usd, _usd('15.0376'));
  });

  test('returns of an invoice carry their settlement', () {
    final list = [
      for (final r
          in apiData('$_returns/returns_of_invoice__success_200')!
              as List<Object?>)
        ReturnModel.fromJson(r! as Map<String, Object?>),
    ];
    expect(list, isNotEmpty);
    expect(list.first.reissuedInvoiceId, isNotNull);
    expect(list.first.settlement.debtReduced.usd, isA<MoneyValue>());
  });

  test('a refund is its own type: amount in its currency', () {
    final refund = RefundModel.fromJson(const {
      'usd': 1.5,
      'currency': 'syp',
      'amount': 199.5,
      'method': 'bank_transfer',
    });
    expect(refund.usd, _usd('1.5'));
    expect(refund.amount, _syp('199.5'));
    expect(refund.method, PaymentMethod.bankTransfer);
    expect(RefundModel.fromJson(refund.toJson()).amount, refund.amount);
  });

  test('a payment: amount in its currency, value and allocation', () {
    final payment = PaymentModel.fromJson(
      _data('$_debts/pay_invoice__success_201'),
    );
    expect(payment.currency, MoneyCurrency.usd);
    expect(payment.amount, _usd('5'));
    expect(payment.value.syp, _syp('665'));
    expect(payment.allocations.single.amountUsd, _usd('5'));
  });

  test('the customer account: balances and open invoices', () {
    final account = CustomerAccountModel.fromJson(
      _data('$_debts/customer_account__success_200'),
    );
    expect(account.customer.name, 'د. منى حداد');
    expect(account.outstandingDebt.usd, _usd('17.96'));
    expect(account.openInvoicesCount, 2);
    expect(account.openInvoices.first.paymentStatus, PaymentStatus.partial);
    expect(account.openInvoices.first.dueDate, DateTime.parse('2026-12-31'));
  });

  test('bad data is an error, never a silent zero', () {
    final json = _data('$_sale/2_add_product__success_201');
    expect(
      () => InvoiceModel.fromJson({
        ...json,
        'totals': const {
          'real': {'usd': 'x', 'syp': 1},
          'adjusted': {'usd': 1, 'syp': 1},
        },
      }),
      throwsFormatException,
    );
  });
}
