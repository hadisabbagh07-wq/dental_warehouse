import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/credit_status_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/new_sale_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_state.dart';

/// The payment sheet of one sale: payment type, paid amount, the
/// credit-limit warning and the save. Money maths come from
/// `settlePayment` / `exceedsCredit`; the save sends the draft's
/// idempotency key, so a repeated tap or retry can never make two
/// invoices.
class SaleCheckoutCubit extends Cubit<SaleCheckoutState> {
  new(this._creator, this._credit) : super(const SaleCheckoutState());

  final InvoiceCreator _creator;
  final CustomerCreditRepo _credit;

  SaleDraftModel? _draft;
  InvoiceTotals? _totals;

  /// Credit statuses read in this sheet, by customer and currency.
  final Map<(CustomerId, Currency), ApiResult<CreditStatusModel>> _statuses =
      {};

  /// Called when the sheet opens and whenever the draft changes under it
  /// (a customer picked or added).
  /// A changed draft (new rate, quantities, customer) clears the last
  /// save error: it was about the sale as it was.
  Future<void> update(SaleDraftModel draft, InvoiceTotals totals) async {
    final changed = _draft != null && _draft != draft;
    _draft = draft;
    _totals = totals;
    await _recompute(
      changed ? state.copyWith(error: null, rejection: null) : state,
    );
  }

  Future<void> setType(PaymentType type) =>
      _recompute(state.copyWith(type: type, error: null, rejection: null));

  Future<void> setPaidText(String text) async {
    final draft = _draft;
    if (draft == null) return;
    final (paid, error) = switch (AmountInput.parse(text, draft.currency)) {
      Valid(:final value) => (value, null),
      Invalid(:final fieldErrors) => (
        null,
        fieldErrors[AmountInput.field]!.first,
      ),
    };
    await _recompute(
      state.copyWith(paidText: text, paid: paid, paidError: error),
    );
  }

  /// Saves the sale once. Ignored while a save runs or after success.
  Future<void> save() async {
    final draft = _draft;
    final totals = _totals;
    if (draft == null || totals == null || !state.canSave) return;
    emit(state.copyWith(saving: true, error: null, rejection: null));
    final sale = NewSaleModel(
      currency: draft.currency,
      tier: draft.tier,
      rate: draft.rate,
      payment: _plan(state)!,
      customerId: draft.customer?.id,
      lines: [
        for (final l in totals.lines)
          NewSaleLineModel(
            productId: draft.lines
                .firstWhere((d) => d.productId.value == l.line.productId)
                .productId,
            quantity: l.line.quantity,
            unitPrice: l.unitPrice,
            basePrice: l.basePrice,
          ),
      ],
    );
    final result = await _creator.createSale(
      sale,
      idempotencyKey: draft.idempotencyKey,
    );
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => state.copyWith(saving: false, saved: data),
      Failure(:final error) => state.copyWith(
        saving: false,
        error: error,
        rejection: SaleRejectionModel.of(error),
      ),
    });
  }

  PaymentPlan? _plan(SaleCheckoutState s) => switch (s.type) {
    PaymentType.cash => const PaymentPlan.cash(),
    PaymentType.credit => const PaymentPlan.credit(),
    PaymentType.partial => PaymentPlan.partial(
      s.paid ?? Money.zero(_draft!.currency),
    ),
  };

  Future<void> _recompute(SaleCheckoutState next) async {
    final draft = _draft;
    final totals = _totals;
    if (draft == null || totals == null) {
      emit(next);
      return;
    }
    final settlement = settlePayment(
      _plan(next)!,
      total: totals.total,
      hasCustomer: draft.customer != null,
    );
    final customer = draft.customer;
    final debt = switch (settlement) {
      PaymentSettled(:final debtAdded) when debtAdded.isPositive => debtAdded,
      _ => null,
    };
    if (customer == null || debt == null) {
      emit(
        next.copyWith(settlement: settlement, credit: const CreditCheck.none()),
      );
      return;
    }
    final key = (customer.id, draft.currency);
    final known = _statuses[key];
    if (known == null) {
      emit(
        next.copyWith(
          settlement: settlement,
          credit: const CreditCheck.checking(),
        ),
      );
      final result = await _credit.creditStatus(customer.id, draft.currency);
      if (isClosed) return;
      _statuses[key] = result;
      // Only the latest change may answer.
      if (_draft?.customer?.id != customer.id ||
          _draft?.currency != draft.currency) {
        return;
      }
      emit(state.copyWith(credit: _check(result, debt)));
      return;
    }
    emit(next.copyWith(settlement: settlement, credit: _check(known, debt)));
  }

  static CreditCheck _check(ApiResult<CreditStatusModel> status, Money debt) =>
      switch (status) {
        Failure() => const CreditCheck.unavailable(),
        Success(:final data)
            when exceedsCredit(debtAdded: debt, headroom: data.headroom) =>
          CreditCheck.exceeded(
            limit: data.limit,
            over: data.limit == null ? null : debt - data.headroom!,
          ),
        Success() => const CreditCheck.ok(),
      };
}
