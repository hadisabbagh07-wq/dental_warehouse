import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:json_annotation/json_annotation.dart';

part 'sale_invoice_request.g.dart';

/// The payment of a payment correction (old `/sales-invoices` API, removed
/// with corrections in PR 40).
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
