import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';

/// The finalize sheet of one sale: "مدفوعة" or "دين", payment currency
/// and method, the due date (debt), and the finalize. The
/// server decides the totals, what is paid and the debt; a failed
/// finalize is never retried automatically (no Idempotency-Key yet).
class SaleCheckoutCubit extends Cubit<SaleCheckoutState> {
  new(this._repo, {MoneyCurrency currency = MoneyCurrency.syp})
    : super(SaleCheckoutState(currency: currency));

  final SaleDraftRepo _repo;

  void setMode(PaymentMode mode) =>
      emit(state.copyWith(mode: mode, error: null));

  void setCurrency(MoneyCurrency currency) =>
      emit(state.copyWith(currency: currency, error: null));

  void setMethod(PaymentMethod method) =>
      emit(state.copyWith(method: method, error: null));

  void setPrintChoice(PrintChoice choice) =>
      emit(state.copyWith(printChoice: choice));

  void dismissError() => emit(state.copyWith(error: null));

  void setDueDate(DateTime? date) => emit(state.copyWith(dueDate: date));

  /// Finalizes [draft] once. Ignored while a finalize runs, after success,
  /// or when the choice is incomplete. Printing comes after it and never
  /// sends it again.
  Future<void> save(InvoiceModel draft) async {
    if (!state.canSave(draft)) return;
    emit(state.copyWith(saving: true, error: null));
    final s = state;
    final result = await _repo.finalize(
      draft.id,
      FinalizeRequest(
        paymentMode: s.mode,
        paymentCurrency: s.currency,
        paymentMethod: s.method,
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
