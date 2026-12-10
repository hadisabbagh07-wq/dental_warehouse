import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_audit/invoice_audit_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/invoice_audit/invoice_audit_state.dart';

/// Loads who corrected the invoice's payment, when, from what to what and
/// why.
class InvoiceAuditCubit extends Cubit<InvoiceAuditState> {
  new(this._reader, this.id) : super(const InvoiceAuditState.loading());

  final InvoiceAuditReader _reader;
  final SaleInvoiceId id;

  /// First load and "retry".
  Future<void> load() async {
    emit(const InvoiceAuditState.loading());
    final result = await _reader.audit(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) when data.isEmpty => const InvoiceAuditState.empty(),
      Success(:final data) => InvoiceAuditState.success(entries: data),
      Failure(:final error) => InvoiceAuditState.failure(error: error),
    });
  }
}
