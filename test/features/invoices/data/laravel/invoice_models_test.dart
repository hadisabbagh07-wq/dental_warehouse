import 'package:dental_warehouse/core/data/models/page_data.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/features/invoices/data/models/customer_account_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../../helpers/api_fixtures.dart';

const _sale = '08_invoice_sale_flow';
const _returns = '09_returns_new_invoice';
const _debts = '10_payments_debts';

Map<String, Object?> _data(String name) =>
    apiData(name)! as Map<String, Object?>;

MoneyValue _usd(String text) => MoneyValue.parse(text, Currency.usd);
MoneyValue _syp(String text) => MoneyValue.parse(text, Currency.syp);

/// The draft as a server before v14 sends it: the lines have no price or
/// category key of their own.
Map<String, Object?> _beforeV14() {
  final json = _data('$_sale/2_add_product__success_201');
  return {
    ...json,
    'items': [
      for (final line in json['items']! as List<Object?>)
        {...line! as Map<String, Object?>}
          ..remove('price_tier')
          ..remove('category_key'),
    ],
  };
}

bool _isInvoice(Object? data) =>
    data is Map && data.containsKey('invoice_number') && data['totals'] != null;

void main() {
  test('payment methods: cash, card, bank_transfer, unknown', () {
    InvoicePaymentEntryModel entry(String? method) =>
        InvoicePaymentEntryModel.fromJson({
          'payment_id': 1,
          'amount': const {'usd': '10', 'syp': '130000'},
          'currency': 'usd',
          'method': method,
        });
    expect(entry('card').method, PaymentMethod.card);
    expect(entry('bank_transfer').method, PaymentMethod.bankTransfer);
    expect(entry('cheque').method, PaymentMethod.unknown);
    expect(entry(null).method, PaymentMethod.cash);
  });

  group('every invoice in the collection parses', () {
    final fixtures = [
      for (final folder in const [_sale, _returns, _debts])
        ...allApiFixtures(folder: folder),
      ...allApiFixtures(folder: '11_settle_debt_new_invoice'),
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
    expect(draft.exchangeRate, _syp('133'));
    expect(draft.customer?.shopName, 'صيدلية الحياة');
    expect(draft.seller?.name, 'سامر (وركر)');
    expect(draft.totals.adjusted.syp, _syp('690'));
    expect(draft.totals.real, isNull);
    expect(draft.payment.status, PaymentStatus.unpaid);
    expect(draft.returns.deadline, isNull);
    expect(draft.returns.isWindowOpen, isFalse);
    final line = draft.items.single;
    expect(line.quantity, 3);
    expect(line.adjustedUnitPrice.usd, _usd('1.75'));
    expect(line.realUnitPrice, isNull);
    expect(line.isPriceEdited, isFalse);
    expect(line.priceTier, PriceTier.first);
    expect(line.categoryKey, 'human');
    expect(line.priceLabels, PriceLabelSet.doctorPublic);
    expect(draft.paymentStatus, PaymentStatus.unpaid);
    expect(draft.expiresAt, DateTime.utc(2026, 12, 24, 20, 55, 13));
    final copy = draft.withItems(const []);
    expect(copy.expiresAt, draft.expiresAt);
    expect(copy.paymentStatus, draft.paymentStatus);
  });

  test('a server before v14: no price_tier or category_key on lines', () {
    final draft = InvoiceModel.fromJson(_beforeV14());
    final line = draft.items.single;
    expect(line.priceTier, isNull);
    expect(line.categoryKey, isNull);
    expect(line.priceLabels, PriceLabelSet.fallback);
  });

  group('items[].price_tier and category_key', () {
    InvoiceItemModel item(Map<String, Object?> extra) =>
        InvoiceItemModel.fromJson({
          'id': 7,
          'product_id': 1,
          'product_name': 'كومبوزيت',
          'quantity': 2,
          'adjusted_unit_price': const {'usd': '45', 'syp': '585000'},
          'adjusted_line_total': const {'usd': '90', 'syp': '1170000'},
          ...extra,
        });

    test('reads the tier and the main key', () {
      final line = item({'price_tier': 'second', 'category_key': 'dental'});
      expect(line.priceTier, PriceTier.second);
      expect(line.categoryKey, 'dental');
      expect(line.priceLabels, PriceLabelSet.doctorStudent);
    });

    test('labs lines are named طبيب / عموم', () {
      final line = item({'price_tier': 'first', 'category_key': 'labs'});
      expect(line.priceLabels, PriceLabelSet.doctorPublic);
    });

    test('an unknown tier value is null, not a crash', () {
      expect(item({'price_tier': 'third'}).priceTier, isNull);
    });

    test('every line with its own tier: per-line prices', () {
      final draft = InvoiceModel.fromJson(
        _data('$_sale/2_add_product__success_201'),
      );
      final target = draft.withItems([
        item({'price_tier': 'second', 'category_key': 'dental'}),
        item({'price_tier': 'first', 'category_key': 'human'}),
      ]);
      expect(target.hasLinePrices, isTrue);
      expect(target.items.map(target.tierOf), [
        PriceTier.second,
        PriceTier.first,
      ]);
      expect(target.newLineTier, PriceTier.first);
    });

    test('one line without a tier: still the invoice price', () {
      final draft = InvoiceModel.fromJson(
        _data('$_sale/2_add_product__success_201'),
      );
      final mixed = draft.withItems([
        item({'price_tier': 'first'}),
        item(const {}),
      ]);
      expect(mixed.hasLinePrices, isFalse);
    });
  });

  group('the price of the lines', () {
    test('one line switched: only that line is on second', () {
      final invoice = InvoiceModel.fromJson(
        _data('$_sale/6_change_the_price_of_one_line__success_200'),
      );
      expect(invoice.hasLinePrices, isTrue);
      expect(invoice.priceTier, PriceTier.first);
      expect(invoice.items.map(invoice.tierOf), [
        PriceTier.second,
        PriceTier.first,
        PriceTier.second,
      ]);
      expect(invoice.newLineTier, PriceTier.first);
    });

    test('price_tier on the invoice moves every line', () {
      final all = InvoiceModel.fromJson(
        _data('$_sale/8_change_the_price_of_all_lines__success_200'),
      );
      expect(all.items.map(all.tierOf).toSet(), {PriceTier.first});
    });

    test('a server before v14: every line is sold at the invoice price', () {
      final second = InvoiceModel.fromJson({
        ..._beforeV14(),
        'price_tier': 'second',
      });
      expect(second.hasLinePrices, isFalse);
      expect(second.items.map(second.tierOf).toSet(), {PriceTier.second});
      expect(second.newLineTier, PriceTier.second);
    });

    test('an empty draft has no line prices', () {
      final empty = InvoiceModel.fromJson(
        _data('$_sale/1_open_invoice_worker__success_201'),
      );
      expect(empty.hasLinePrices, isFalse);
    });

    test('an unknown value is null, not a crash', () {
      final odd = InvoiceModel.fromJson({
        ..._beforeV14(),
        'price_tier': 'third',
      });
      expect(odd.priceTier, isNull);
      expect(odd.newLineTier, PriceTier.first);
    });
  });

  test('admins get no list prices: real_* are optional', () {
    final admin = InvoiceModel.fromJson(
      _data('$_sale/10_adjust_prices_admin__success_200'),
    );
    expect(admin.totals.real, isNull);
    expect(admin.items.every((i) => i.realUnitPrice == null), isTrue);
    expect(admin.items.where((i) => i.isPriceEdited), isEmpty);
  });

  test('the super admin example still parses its real_* amounts', () {
    final invoice = InvoiceModel.fromJson(
      _data('$_sale/12b_invoice_as_admin_vs_super_admin__success_200'),
    );
    expect(invoice.totals.real?.usd, _usd('9.8'));
    expect(invoice.items.first.realUnitPrice?.syp, _syp('230'));
  });

  test('a final invoice: payments, window, no expiry', () {
    final invoice = InvoiceModel.fromJson(
      _data('$_sale/11_finalize_full_syp__success_200'),
    );
    expect(invoice.status, InvoiceStatus.finalized);
    expect(invoice.payment.status, PaymentStatus.paid);
    expect(invoice.paymentStatus, PaymentStatus.paid);
    expect(invoice.expiresAt, isNull);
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
    expect(tap.invoice.payment.status, PaymentStatus.unpaid);
    expect(tap.invoice.returns.returned.usd, _usd('2.8'));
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
    expect(payment.currency, MoneyCurrency.syp);
    expect(payment.amount, _syp('1000'));
    expect(payment.value.usd, _usd('7.53'));
    expect(payment.allocations.single.amountUsd, _usd('7.53'));
  });

  test('the customer account: balances and open invoices', () {
    final account = CustomerAccountModel.fromJson(
      _data('$_debts/customer_account__success_200'),
    );
    expect(account.customer.name, 'د. منى حداد');
    expect(account.outstandingDebt.usd, _usd('44.47'));
    expect(account.openInvoicesCount, 2);
    expect(account.openInvoices.first.paymentStatus, PaymentStatus.partial);
    expect(account.openInvoices.first.dueDate, DateTime.parse('2027-01-13'));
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
      throwsA(
        isA<CheckedFromJsonException>()
            .having((e) => e.key, 'key', 'usd')
            .having((e) => e.innerError, 'cause', isFormatException),
      ),
    );
  });
}
