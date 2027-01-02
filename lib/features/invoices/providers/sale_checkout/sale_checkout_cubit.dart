import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';

/// The finalize sheet of one sale: "مدفوعة" or "دين", payment currency,
/// the due date (debt), and the finalize, always in cash: the sheet asks
/// for no payment method (Saleh, 2027-01-02). The server decides the
/// totals, what is paid and the debt; a failed finalize is never retried
/// automatically (no Idempotency-Key yet).
class SaleCheckoutCubit extends Cubit<SaleCheckoutState> {
  new(this._repo, {MoneyCurrency currency = MoneyCurrency.syp})
    : super(SaleCheckoutState(currency: currency));

  final SaleDraftRepo _repo;

  void setMode(PaymentMode mode) =>
      emit(state.copyWith(mode: mode, error: null));

  void setCurrency(MoneyCurrency currency) =>
      emit(state.copyWith(currency: currency, error: null));

  void dismissError() => emit(state.copyWith(error: null));

  void setDueDate(DateTime? date) => emit(state.copyWith(dueDate: date));

  /// Finalizes [draft] once. Ignored while a finalize runs, after success,
  /// or when the choice is incomplete. The receipt then prints [copies];
  /// printing never sends the sale again.
  Future<void> save(InvoiceModel draft, {int copies = 1}) async {
    if (!state.canSave(draft)) return;
    emit(state.copyWith(saving: true, copies: copies, error: null));
    final s = state;
    final result = await _repo.finalize(
      draft.id,
      FinalizeRequest(
        paymentMode: s.mode,
        paymentCurrency: s.currency,
        dueDate: s.mode == PaymentMode.debt ? s.dueDate : null,
      ),
    );
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => state.copyWith(saving: false, saved: data),
      Failure(:final error) => state.copyWith(saving: false, error: error),
    });
  }
}
