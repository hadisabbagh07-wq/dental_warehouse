import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/invoices_query_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/payment_status_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/api_fixtures.dart';

const _sale = '08_invoice_sale_flow';
const _returns = '09_returns_new_invoice';

/// The collection's body with its `{{variables}}` set to [ids].
Object? _body(String name, [Map<String, Object> ids = const {}]) {
  Object? fill(Object? value) => switch (value) {
    final Map<String, Object?> map => {
      for (final e in map.entries) e.key: fill(e.value),
    },
    final List<Object?> list => [for (final v in list) fill(v)],
    final String s when s.startsWith('{{') => ids[s] ?? s,
    _ => value,
  };
  return fill(apiFixture(name).requestBody);
}

void main() {
  _paymentStatusTests();

  test('open a draft', () {
    expect(
      const OpenDraftRequest(customerId: 9).toJson(),
      _body('$_sale/open_draft_to_cancel__success_201'),
    );
    expect(const OpenDraftRequest().toJson(), isEmpty, reason: 'walk-in');
  });

  test('add by product id or by barcode', () {
    expect(
      const AddItemRequest.product(4, quantity: 3).toJson(),
      _body('$_sale/2_add_product__success_201'),
    );
    expect(
      const AddItemRequest.barcode('6291000000110', quantity: 2).toJson(),
      _body('$_sale/3_add_product_by_barcode__success_201'),
    );
  });

  test('change a quantity', () {
    expect(
      const QuantityRequest(4).toJson(),
      _body('$_sale/5_change_item_quantity__success_200'),
    );
  });

  test('open and update send only what is set', () {
    expect(const UpdateDraftRequest(notes: 'تسليم بكرا').toJson(), {
      'notes': 'تسليم بكرا',
    });
    expect(
      const UpdateDraftRequest(
        customerId: 4,
        priceTier: PriceTier.second,
      ).toJson(),
      {'customer_id': 4, 'price_tier': 'second'},
    );
    expect(
      const UpdateDraftRequest(
        priceTier: PriceTier.first,
        notes: 'تسليم بكرا',
      ).toJson(),
      _body('$_sale/8_change_the_price_of_all_lines__success_200'),
    );
    expect(const OpenDraftRequest(priceTier: PriceTier.first).toJson(), {
      'price_tier': 'first',
    });
  });

  test('switch one line to its other price', () {
    expect(
      const LinePriceTierRequest(PriceTier.second).toJson(),
      _body('$_sale/6_change_the_price_of_one_line__success_200'),
    );
    expect(const LinePriceTierRequest(PriceTier.first).toJson(), {
      'price_tier': 'first',
    });
  });

  test('edit prices: unit price in the chosen currency', () {
    expect(
      EditPricesRequest(
        currency: MoneyCurrency.syp,
        items: [
          EditedPriceRequest(
            id: 34,
            adjustedUnitPrice: MoneyValue.parse('150', Currency.syp),
          ),
        ],
      ).toJson(),
      _body('$_sale/10_adjust_prices_admin__success_200', {
        '{{second_item_id}}': 34,
      }),
    );
    expect(
      EditedPriceRequest(
        id: 1,
        adjustedUnitPrice: MoneyValue.parse('1.1278', Currency.usd),
      ).toJson(),
      {'id': 1, 'adjusted_unit_price': 1.1278},
    );
  });

  test('finalize: full in SYP, cash by default', () {
    expect(
      const FinalizeRequest(
        paymentMode: PaymentMode.full,
        paymentCurrency: MoneyCurrency.syp,
      ).toJson(),
      _body('$_sale/11_finalize_full_syp__success_200'),
    );
  });

  test('finalize: debt with a due date, by card; never partial or '
      'paid_amount', () {
    final body = FinalizeRequest(
      paymentMode: PaymentMode.debt,
      paymentCurrency: MoneyCurrency.usd,
      paymentMethod: PaymentMethod.card,
      dueDate: DateTime(2026, 12, 31),
    ).toJson();
    expect(body, {
      'payment_mode': 'debt',
      'payment_currency': 'usd',
      'payment_method': 'card',
      'due_date': '2026-12-31',
    });
    expect(body.containsKey('paid_amount'), isFalse);
  });

  test('finalize offers only full and debt', () {
    expect(PaymentMode.values.map((m) => m.name), ['full', 'debt']);
  });

  test('reissue with store credit, or a refund in SYP', () {
    expect(
      const ReissueRequest(settlement: ReturnSettlement.storeCredit).toJson(),
      _body('$_returns/3_issue_the_new_invoice__success_201'),
    );
    final oneShot =
        _body(
              '$_returns/one_request_return_new_invoice_refund_syp__success_201',
            )!
            as Map<String, Object?>;
    expect(
      const ReissueRequest(
        settlement: ReturnSettlement.refund,
        refundCurrency: MoneyCurrency.syp,
        refundMethod: PaymentMethod.cash,
        reason: 'الزبون غيّر رأيو',
      ).toJson(),
      {...oneShot}..remove('items'),
    );
  });

  test('pay an invoice', () {
    expect(
      PayInvoiceRequest(
        amount: MoneyValue.parse('1000', Currency.syp),
        currency: MoneyCurrency.syp,
      ).toJson(),
      _body('10_payments_debts/pay_invoice__success_201'),
    );
  });

  test('list query: only what is set, dates as YYYY-MM-DD', () {
    expect(
      const InvoicesQueryRequest(status: InvoiceStatus.finalized).toJson(),
      {'status': 'final', 'page': 1, 'per_page': 15},
    );
    expect(
      InvoicesQueryRequest(
        customerName: 'منى',
        dateFrom: DateTime(2026, 12),
        dateTo: DateTime(2026, 12, 13),
        page: 2,
      ).toJson(),
      {
        'customer_name': 'منى',
        'date_from': '2026-12-01',
        'date_to': '2026-12-13',
        'page': 2,
        'per_page': 15,
      },
    );
  });
}

void _paymentStatusTests() {
  const folder = '10_payments_debts';
  test('PaymentStatusRequest.paid equals the collection body', () {
    expect(
      const PaymentStatusRequest.paid(currency: MoneyCurrency.syp).toJson(),
      apiFixture('$folder/change_payment_status_paid_debt__success_200')
          .requestBody,
    );
  });

  test('PaymentStatusRequest: card, bank transfer, note and "دين"', () {
    expect(
      const PaymentStatusRequest.paid(
        currency: MoneyCurrency.usd,
        method: PaymentMethod.bankTransfer,
        note: 'حوالة',
      ).toJson(),
      {
        'payment_status': 'paid',
        'currency': 'usd',
        'method': 'bank_transfer',
        'note': 'حوالة',
      },
    );
    expect(const PaymentStatusRequest.unpaid().toJson(), {
      'payment_status': 'unpaid',
    });
    expect(const PaymentStatusRequest.unpaid(reason: 'خطأ').toJson(), {
      'payment_status': 'unpaid',
      'reason': 'خطأ',
    });
  });
}
