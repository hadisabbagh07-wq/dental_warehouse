import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/returns_request.dart';
import 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_state.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_state.dart';

/// "تسديد دين": one payment on invoice [id], which keeps its number. The
/// server decides whether the amount fits what is left and computes the
/// new remaining; a failed payment is never retried automatically (no
/// Idempotency-Key yet).
class DebtPaymentCubit extends Cubit<DebtPaymentState> {
  new(
    this._reader,
    this._debts,
    this.id, {
    this.startCurrency = MoneyCurrency.syp,
  }) : super(const DebtPaymentState.loading());

  final InvoiceReader _reader;
  final DebtsRepo _debts;
  final int id;

  /// The payment currency the form starts with.
  final MoneyCurrency startCurrency;

  Future<void> load() async {
    emit(const DebtPaymentState.loading());
    final result = await _reader.invoice(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => DebtPaymentState.ready(
        invoice: data,
        currency: startCurrency,
      ),
      Failure(:final error) => DebtPaymentState.failure(error: error),
    });
  }

  /// A new currency re-reads the typed amount in it; "كامل المتبقي"
  /// follows the currency.
  void setCurrency(MoneyCurrency currency) {
    if (state case final DebtPaymentReady s when !s.saving) {
      final next = s.copyWith(currency: currency, error: null);
      emit(next);
      if (s.full) {
        payRemaining();
      } else {
        setAmountText(next.amountText);
      }
    }
  }

  void setMethod(PaymentMethod method) {
    if (state case final DebtPaymentReady s when !s.saving) {
      emit(s.copyWith(method: method, error: null));
    }
  }

  void setAmountText(String text) {
    if (state case final DebtPaymentReady s when !s.saving) {
      final (amount, error) = switch (AmountInput.parseValue(
        text,
        s.currency.currency,
      )) {
        Valid(:final value) => (value, null),
        Invalid(:final fieldErrors) => (
          null,
          fieldErrors[AmountInput.field]!.first,
        ),
      };
      emit(
        s.copyWith(
          amountText: text,
          amount: amount,
          amountError: error,
          full: false,
          error: null,
        ),
      );
    }
  }

  /// Pays everything that is left, in the chosen currency, exactly as the
  /// server sent it.
  void payRemaining() {
    if (state case final DebtPaymentReady s when !s.saving) {
      final remaining = s.remaining;
      emit(
        s.copyWith(
          amountText: remaining.toDecimalString(),
          amount: remaining,
          amountError: null,
          full: true,
          error: null,
        ),
      );
    }
  }

  /// Records the payment once. Ignored while one runs or when the amount
  /// is missing or invalid.
  Future<void> pay() async {
    final s = state;
    if (s is! DebtPaymentReady || !s.canPay) return;
    emit(s.copyWith(saving: true, error: null));
    final result = await _debts.pay(
      id,
      PayInvoiceRequest(
        amount: s.amount!,
        currency: s.currency,
        method: s.method,
      ),
    );
    if (isClosed) return;
    switch (result) {
      case Failure(:final error):
        emit(s.copyWith(saving: false, error: error));
      case Success(:final data):
        // The new remaining comes from the server: read the invoice again.
        final fresh = await _reader.invoice(id);
        if (isClosed) return;
        emit(
          DebtPaymentState.done(
            payment: data,
            invoice: fresh.dataOrNull,
            customerName: s.invoice.customer?.name,
          ),
        );
    }
  }
}
