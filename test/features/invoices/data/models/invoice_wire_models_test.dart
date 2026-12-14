import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> invoiceJson({
  Map<String, Object?> overrides = const {},
  Map<String, Object?> lineOverrides = const {},
}) => {
  'id': 501,
  'number': 'S-000501',
  'created_at': '2026-12-09T10:00:00Z',
  'currency': 'USD',
  'price_tier': 'student',
  'exchange_rate': 13000,
  'payment_type': 'partial',
  'total_minor': 8000,
  'paid_minor': 3000,
  'debt_added_minor': 5000,
  'customer': {'id': 3, 'name': 'أحمد السيد'},
  'created_by_name': 'سامر الخطيب',
  'lines': [
    {
      'product_id': 1,
      'name': 'كومبوزيت',
      'unit': 'محقنة',
      'quantity': 2,
      'unit_price_minor': 4000,
      'base_price_minor': 4000,
      'total_minor': 8000,
      ...lineOverrides,
    },
  ],
  ...overrides,
};

void main() {
  group('SaleInvoiceResponseModel', () {
    test('maps a valid invoice', () {
      final invoice = SaleInvoiceResponseModel.fromJson(invoiceJson())
          .toInvoice();
      expect(invoice.id, const SaleInvoiceId(501));
      expect(invoice.currency, Currency.usd);
      expect(invoice.tier, PriceTier.student);
      expect(invoice.paymentType, PaymentType.partial);
      expect(invoice.debtAdded, const Money.usdCents(5000));
      expect(
        invoice.customer,
        const InvoiceCustomerModel(id: CustomerId(3), name: 'أحمد السيد'),
      );
      expect(invoice.createdAt, DateTime.utc(2026, 12, 9, 10));
      expect(invoice.lines.single.overridden, isFalse);
    });

    test('round-trips through fromInvoice', () {
      final invoice = SaleInvoiceResponseModel.fromJson(invoiceJson())
          .toInvoice();
      expect(
        SaleInvoiceResponseModel.fromInvoice(invoice).toInvoice(),
        invoice,
      );
    });

    test('a cash sale may have no customer', () {
      final invoice = SaleInvoiceResponseModel.fromJson(
        invoiceJson(
          overrides: {
            'customer': null,
            'payment_type': 'cash',
            'paid_minor': 8000,
            'debt_added_minor': 0,
          },
        ),
      ).toInvoice();
      expect(invoice.customer, isNull);
    });

    test('rejects data it cannot trust', () {
      for (final bad in [
        invoiceJson(overrides: {'id': 0}),
        invoiceJson(overrides: {'number': ' '}),
        invoiceJson(overrides: {'currency': 'EUR'}),
        invoiceJson(overrides: {'price_tier': 'wholesale'}),
        invoiceJson(overrides: {'payment_type': 'barter'}),
        invoiceJson(overrides: {'created_at': 'today'}),
        invoiceJson(overrides: {'exchange_rate': 0}),
        invoiceJson(overrides: {'lines': <Object?>[]}),
        invoiceJson(overrides: {'paid_minor': -1, 'debt_added_minor': 8001}),
        invoiceJson(overrides: {'total_minor': 9000}),
        invoiceJson(overrides: {'debt_added_minor': 4000}),
        invoiceJson(lineOverrides: {'quantity': 0}),
        invoiceJson(lineOverrides: {'product_id': 0}),
        invoiceJson(lineOverrides: {'name': ''}),
        invoiceJson(
          overrides: {
            'customer': {'id': 0, 'name': 'x'},
          },
        ),
      ]) {
        expect(
          () => SaleInvoiceResponseModel.fromJson(bad).toInvoice(),
          throwsA(isA<InvalidDataException>()),
          reason: '$bad',
        );
      }
    });
  });
}
