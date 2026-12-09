import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/exchange_rate.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/error_handler.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_response_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_invoice_request.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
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

  group('CreditStatusResponseModel', () {
    test('no limit; limit with headroom; admin limit', () {
      expect(
        CreditStatusResponseModel.fromJson(const {
          'currency': 'SYP',
          'has_limit': false,
          'headroom_minor': null,
        }).toStatus(Currency.syp),
        const CreditStatusModel(),
      );
      expect(
        CreditStatusResponseModel.fromJson(const {
          'currency': 'USD',
          'has_limit': true,
          'headroom_minor': -2000,
          'limit_minor': 50000,
        }).toStatus(Currency.usd),
        const CreditStatusModel(
          headroom: Money.usdCents(-2000),
          limit: Money.usdCents(50000),
        ),
      );
    });

    test('rejects a limit without headroom or a negative limit', () {
      for (final bad in const [
        {'currency': 'USD', 'has_limit': true},
        {
          'currency': 'USD',
          'has_limit': true,
          'headroom_minor': 1,
          'limit_minor': -1,
        },
      ]) {
        expect(
          () => CreditStatusResponseModel.fromJson(bad).toStatus(Currency.usd),
          throwsA(isA<InvalidDataException>()),
        );
      }
    });

    test('the limit is left out of the JSON when unknown', () {
      expect(
        CreditStatusResponseModel.fromStatus(
          const CreditStatusModel(headroom: Money.syp(5)),
          Currency.syp,
        ).toJson(),
        {'currency': 'SYP', 'has_limit': true, 'headroom_minor': 5},
      );
    });
  });

  test('NewSaleModel.fromTotals sends exactly what the user saw', () {
    final rate = ExchangeRate(13000);
    final calculator = InvoiceCalculator(
      currency: Currency.syp,
      tier: PriceTier.retail,
      rate: rate,
      permissions: const <Permission>{},
    );
    final prices = ProductPrices.validate(
      retail: const Money.usdCents(4500),
      student: const Money.usdCents(4000),
    )!;
    final totals = calculator.totals([
      InvoiceLine(
        productId: 1,
        prices: prices,
        quantity: 2,
        stockAvailable: 40,
        priceOverride: const Money.syp(560000),
      ),
    ]);
    final sale = NewSaleModel.fromTotals(
      totals,
      calculator: calculator,
      payment: const PaymentPlan.credit(),
      customerId: const CustomerId(2),
    );
    expect(sale.currency, Currency.syp);
    expect(sale.tier, PriceTier.retail);
    expect(sale.rate, rate);
    expect(sale.customerId, const CustomerId(2));
    expect(
      sale.lines.single,
      const NewSaleLineModel(
        productId: ProductId(1),
        quantity: 2,
        unitPrice: Money.syp(560000),
        basePrice: Money.syp(585000),
      ),
    );
    expect(SaleInvoiceRequest.fromSale(sale).toJson()['payment'], {
      'type': 'credit',
    });
  });
}
