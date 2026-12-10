import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_audit_model.freezed.dart';

/// How an invoice was paid at one point in its history.
@freezed
abstract class PaymentSnapshotModel with _$PaymentSnapshotModel {
  const factory({
    required PaymentType type,
    required Money paid,
    required Money debtAdded,
  }) = _PaymentSnapshotModel;
}

/// One payment-type correction, as the server's audit log keeps it.
@freezed
abstract class InvoiceAuditEntryModel with _$InvoiceAuditEntryModel {
  const factory({
    required DateTime at,
    required String byName,
    required PaymentSnapshotModel before,
    required PaymentSnapshotModel after,
    required String reason,
  }) = _InvoiceAuditEntryModel;
}
