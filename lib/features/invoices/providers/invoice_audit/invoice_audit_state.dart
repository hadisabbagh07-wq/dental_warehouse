import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_audit_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_audit_state.freezed.dart';

/// The correction history of one invoice (`correctPayment`).
@freezed
sealed class InvoiceAuditState with _$InvoiceAuditState {
  const factory loading() = InvoiceAuditLoading;

  /// Oldest first, as the server sends them.
  const factory success({required List<InvoiceAuditEntryModel> entries}) =
      InvoiceAuditSuccess;

  const factory empty() = InvoiceAuditEmpty;

  const factory failure({required ApiError error}) = InvoiceAuditFailure;
}
