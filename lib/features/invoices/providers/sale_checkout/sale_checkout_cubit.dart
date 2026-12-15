import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';

/// The finalize sheet of one sale: payment mode, payment currency and
/// method, the paid amount (partial), the due date, and the finalize. The
/// server decides the totals, what is paid and the debt; a failed
/// finalize is never retried automatically (no Idempotency-Key yet).
class SaleCheckoutCubit extends Cubit<SaleCheckoutState> {
  new(this._repo, {MoneyCurrency currency = MoneyCurrency.syp})
    : super(SaleCheckoutState(currency: currency));

  final SaleDraftRepo _repo;

  void setMode(PaymentMode mode) =>
      emit(state.copyWith(mode: mode, error: null));

  /// A new currency re-reads the typed amount in it.
  void setCurrency(MoneyCurrency currency) {
    emit(state.copyWith(currency: currency, error: null));
    setPaidText(state.paidText);
  }

  void setMethod(PaymentMethod method) =>
      emit(state.copyWith(method: method, error: null));

  void setDueDate(DateTime? date) => emit(state.copyWith(dueDate: date));

  void setPaidText(String text) {
    final (paid, error) = switch (AmountInput.parseValue(
      text,
      state.currency.currency,
    )) {
      Valid(:final value) => (value, null),
      Invalid(:final fieldErrors) => (
        null,
        fieldErrors[AmountInput.field]!.first,
      ),
    };
    emit(
      state.copyWith(paidText: text, paid: paid, paidError: error, error: null),
    );
  }

  /// Finalizes [draft] once. Ignored while a finalize runs, after success,
  /// or when the choice is incomplete.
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
        paidAmount: s.mode == PaymentMode.partial ? s.paid : null,
        dueDate: s.mode == PaymentMode.full ? null : s.dueDate,
      ),
    );
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => state.copyWith(saving: false, saved: data),
      Failure(:final error) => state.copyWith(saving: false, error: error),
    });
  }
}
