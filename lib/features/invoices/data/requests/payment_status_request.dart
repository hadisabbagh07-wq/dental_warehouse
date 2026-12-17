import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:json_annotation/json_annotation.dart';

part 'payment_status_request.g.dart';

/// `payment_status` of `PATCH /invoices/{id}/payment-status`. The server
/// answers `unpaid` back as the invoice's status after "دين".
@JsonEnum()
enum PaymentStatusChange { paid, unpaid }

/// Body of `PATCH /invoices/{id}/payment-status` (admin, final invoices):
/// [PaymentStatusRequest.paid] records one payment for everything still
/// due; [PaymentStatusRequest.unpaid] voids this invoice's payments.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  fieldRename: FieldRename.snake,
)
final class PaymentStatusRequest {
  /// "مدفوعة": [currency] and [method], with an optional [note].
  const new paid({
    required MoneyCurrency this.currency,
    PaymentMethod this.method = PaymentMethod.cash,
    this.note,
  }) : paymentStatus = PaymentStatusChange.paid,
       reason = null;

  /// "دين": an optional [reason].
  const new unpaid({this.reason})
    : paymentStatus = PaymentStatusChange.unpaid,
      currency = null,
      method = null,
      note = null;

  final PaymentStatusChange paymentStatus;
  final MoneyCurrency? currency;
  final PaymentMethod? method;
  final String? note;
  final String? reason;

  Map<String, Object?> toJson() => _$PaymentStatusRequestToJson(this);
}
