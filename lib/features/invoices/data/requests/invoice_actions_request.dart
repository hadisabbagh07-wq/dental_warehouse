import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_invoice_request.dart';
import 'package:json_annotation/json_annotation.dart';

part 'invoice_actions_request.g.dart';

/// Body of `POST /sales-invoices/{id}/returns`.
@JsonSerializable(createFactory: false)
class SaleReturnRequest {
  const new(this.lines);

  factory fromPicks(List<ReturnPick> picks) => SaleReturnRequest([
    for (final p in picks)
      SaleReturnLineRequest(lineId: p.lineId, quantity: p.quantity),
  ]);

  final List<SaleReturnLineRequest> lines;

  Map<String, Object?> toJson() => _$SaleReturnRequestToJson(this);
}

@JsonSerializable(createFactory: false)
class SaleReturnLineRequest {
  const new({required this.lineId, required this.quantity});

  @JsonKey(name: 'line_id')
  final int lineId;
  final int quantity;

  Map<String, Object?> toJson() => _$SaleReturnLineRequestToJson(this);
}

/// Body of `POST /sales-invoices/{id}/payment-corrections`.
@JsonSerializable(createFactory: false)
class PaymentCorrectionRequest {
  const new({required this.payment, required this.reason});

  factory fromPlan(PaymentPlan plan, String reason) => PaymentCorrectionRequest(
    payment: SalePaymentRequest.fromPlan(plan),
    reason: reason.trim(),
  );

  final SalePaymentRequest payment;
  final String reason;

  Map<String, Object?> toJson() => _$PaymentCorrectionRequestToJson(this);
}
