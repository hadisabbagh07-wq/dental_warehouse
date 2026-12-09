import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_return_model.freezed.dart';

/// One returned line: [quantity] of the invoice's line [lineId].
@freezed
abstract class SaleReturnLineModel with _$SaleReturnLineModel {
  const factory({required int lineId, required int quantity}) =
      _SaleReturnLineModel;
}

/// A return document, linked to its invoice. Amounts are in the invoice
/// currency, at the invoice's prices.
@freezed
abstract class SaleReturnModel with _$SaleReturnModel {
  const factory({
    required int id,

    /// Shown to people ("R-000031").
    required String number,
    required DateTime createdAt,
    required List<SaleReturnLineModel> lines,
    required Money amount,

    /// "يُخصم من دين الفاتورة".
    required Money debtReduction,

    /// "يُعاد نقداً للزبون".
    required Money cashRefund,
    String? createdByName,
  }) = _SaleReturnModel;
}

/// The machine codes of `POST /sales-invoices/{id}/returns` and
/// `.../payment-corrections` (docs/api_contract.md).
abstract final class ReturnErrorCodes {
  static const invalidReturn = 'invalid_return';
  static const overReturn = 'over_return';
  static const nothingPicked = 'nothing_picked';
  static const invalidCorrection = 'invalid_correction';
  static const reasonRequired = 'reason_required';
  static const hasReturns = 'has_returns';
  static const unchanged = 'unchanged';
  static const customerRequired = 'customer_required';
  static const paidInvalid = 'paid_invalid';
}
