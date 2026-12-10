import 'dart:math';

import 'package:dental_warehouse/core/logic/business/invoice/idempotency_key.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_correction/payment_correction_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/payment_correction/payment_correction_state.dart';

/// Corrects how a saved sale was paid (Admin, `correctPayment`): the new
/// type, the paid amount for partial and a required reason. The rules come
/// from `PaymentCorrection.apply`; the save sends one idempotency key per
/// screen, so a repeated tap never corrects twice.
class PaymentCorrectionCubit extends Cubit<PaymentCorrectionState> {
  new(this._reader, this._corrector, this.id, {Random? random})
    : _random = random ?? Random.secure(),
      super(const PaymentCorrectionState.loading());

  final InvoiceReader _reader;
  final PaymentCorrector _corrector;
  final SaleInvoiceId id;
  final Random _random;
  String? _key;

  /// Reads the invoice (also "retry"). Starts on its current type.
  Future<void> load() async {
    emit(const PaymentCorrectionState.loading());
    final result = await _reader.details(id);
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        final type = data.invoice.paymentType;
        final paid = type == PaymentType.partial ? data.invoice.paid : null;
        emit(
          _recompute(
            PaymentCorrectionState.ready(
              details: data,
              idempotencyKey: _key ??= newIdempotencyKey(_random),
              type: type,
              paid: paid,
              paidText: paid == null ? '' : AmountInput.format(paid),
              after: const PaymentRejected({}),
              result: const CorrectionRejected(),
            ) as PaymentCorrectionReady,
          ),
        );
      case Failure(:final error):
        emit(PaymentCorrectionState.loadFailure(error: error));
    }
  }

  void setType(PaymentType type) => _edit((s) => s.copyWith(type: type));

  /// The partial paid amount as typed (grouped while typing).
  void setPaidText(String text) => _edit((s) {
    final currency = s.details.invoice.currency;
    final (paid, error) = switch (AmountInput.parse(text, currency)) {
      Valid(:final value) => (value, null),
      Invalid(:final fieldErrors) => (
        null,
        fieldErrors[AmountInput.field]!.first,
      ),
    };
    return s.copyWith(paidText: text, paid: paid, paidError: error);
  });

  void setReason(String reason) => _edit((s) => s.copyWith(reason: reason));

  /// Shows what is missing, if anything. True when the correction may be
  /// saved: the screen then asks for confirmation and calls [save].
  bool validate() {
    final s = state;
    if (s is! PaymentCorrectionReady || s.saving) return false;
    emit(s.copyWith(showErrors: true));
    return s.result is CorrectionAccepted && s.paidError == null;
  }

  /// Saves the correction once.
  Future<void> save() async {
    final s = state;
    if (s is! PaymentCorrectionReady ||
        s.saving ||
        s.result is! CorrectionAccepted) {
      return;
    }
    emit(s.copyWith(saving: true, error: null));
    final result = await _corrector.correctPayment(
      id,
      _plan(s),
      reason: s.reason.trim(),
      idempotencyKey: s.idempotencyKey,
    );
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PaymentCorrectionState.done(details: data),
      Failure(:final error) => s.copyWith(saving: false, error: error),
    });
  }

  void _edit(PaymentCorrectionReady Function(PaymentCorrectionReady) change) {
    final s = state;
    if (s is! PaymentCorrectionReady || s.saving) return;
    emit(_recompute(change(s).copyWith(error: null)));
  }

  static PaymentPlan _plan(PaymentCorrectionReady s) => switch (s.type) {
    PaymentType.cash => const PaymentPlan.cash(),
    PaymentType.credit => const PaymentPlan.credit(),
    PaymentType.partial => PaymentPlan.partial(
      s.paid ?? Money.zero(s.details.invoice.currency),
    ),
  };

  static PaymentCorrectionReady _recompute(PaymentCorrectionReady s) {
    final invoice = s.details.toCorrectable();
    final plan = _plan(s);
    return s.copyWith(
      after: settlePayment(
        plan,
        total: invoice.total,
        hasCustomer: invoice.hasCustomer,
      ),
      result: PaymentCorrection.apply(invoice, plan, reason: s.reason),
    );
  }
}
