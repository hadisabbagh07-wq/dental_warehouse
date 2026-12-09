import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sale_invoice_request.g.dart';

/// Body of `POST /sales-invoices`. Amounts are minor units of `currency`
/// (docs/api_contract.md). `customer_id` is sent as null for "زبون نقدي".
@JsonSerializable(createFactory: false, includeIfNull: true)
final class SaleInvoiceRequest {
  new({
    required this.customerId,
    required this.currency,
    required this.priceTier,
    required this.exchangeRate,
    required this.payment,
    required this.lines,
  });

  factory fromSale(NewSaleModel sale) => SaleInvoiceRequest(
    customerId: sale.customerId?.value,
    currency: sale.currency.code,
    priceTier: sale.tier.name,
    exchangeRate: sale.rate.sypPerUsd,
    payment: SalePaymentRequest.fromPlan(sale.payment),
    lines: [
      for (final l in sale.lines)
        SaleLineRequest(
          productId: l.productId.value,
          quantity: l.quantity,
          unitPriceMinor: l.unitPrice.minorUnits,
          basePriceMinor: l.basePrice.minorUnits,
        ),
    ],
  );

  @JsonKey(name: 'customer_id')
  final int? customerId;
  final String currency;
  @JsonKey(name: 'price_tier')
  final String priceTier;
  @JsonKey(name: 'exchange_rate')
  final int exchangeRate;
  final SalePaymentRequest payment;
  final List<SaleLineRequest> lines;

  Map<String, Object?> toJson() => _$SaleInvoiceRequestToJson(this);
}

@JsonSerializable(createFactory: false, includeIfNull: false)
final class SalePaymentRequest {
  new({required this.type, this.paidMinor});

  factory fromPlan(PaymentPlan plan) => SalePaymentRequest(
    type: plan.type.name,
    paidMinor: switch (plan) {
      PartialPayment(:final paid) => paid.minorUnits,
      CashPayment() || CreditPayment() => null,
    },
  );

  final String type;

  /// Only for `partial`.
  @JsonKey(name: 'paid_minor')
  final int? paidMinor;

  Map<String, Object?> toJson() => _$SalePaymentRequestToJson(this);
}

@JsonSerializable(createFactory: false)
final class SaleLineRequest {
  new({
    required this.productId,
    required this.quantity,
    required this.unitPriceMinor,
    required this.basePriceMinor,
  });

  @JsonKey(name: 'product_id')
  final int productId;
  final int quantity;
  @JsonKey(name: 'unit_price_minor')
  final int unitPriceMinor;

  /// What the app showed as the base price; the server stores its own.
  @JsonKey(name: 'base_price_minor')
  final int basePriceMinor;

  Map<String, Object?> toJson() => _$SaleLineRequestToJson(this);
}
