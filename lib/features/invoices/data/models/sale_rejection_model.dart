import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_rejection_model.freezed.dart';

/// Why the server refused one line of a sale.
enum SaleLineProblem {
  /// More than the stock now; [SaleRejectionModel.messages] has the count.
  insufficientStock,

  /// Under the cost without `sell_below_cost`. Shown without figures.
  belowCost,

  /// The product no longer exists.
  productNotFound,

  /// A quantity below 1 (the app never sends one).
  invalidQuantity,
}

/// A refused save, read from the error's codes (never its messages), so
/// the sale screen can mark each line.
@freezed
abstract class SaleRejectionModel with _$SaleRejectionModel {
  const factory({
    /// 409 `rate_changed`: the Super Admin changed the rate since the
    /// draft started.
    @Default(false) bool rateChanged,

    /// Credit or partial without a customer.
    @Default(false) bool customerRequired,

    /// The paid amount of a partial payment is not between 0 and the total.
    @Default(false) bool paidInvalid,

    /// Line index → problems.
    @Default({}) Map<int, Set<SaleLineProblem>> lines,

    /// Field → the server's Arabic messages, shown as sent.
    @Default({}) Map<String, List<String>> messages,
  }) = _SaleRejectionModel;

  const new _();

  /// Null when [error] is not a sale rejection (offline, 403, 5xx...).
  static SaleRejectionModel? of(ApiError error) {
    if (error.type == ApiErrorType.conflict &&
        error.code == SaleErrorCodes.rateChanged) {
      return const SaleRejectionModel(rateChanged: true);
    }
    if (error.type != ApiErrorType.validation || error.fieldCodes.isEmpty) {
      return null;
    }
    final lines = <int, Set<SaleLineProblem>>{};
    var customerRequired = false;
    var paidInvalid = false;
    for (final MapEntry(key: field, value: code) in error.fieldCodes.entries) {
      if (code == SaleErrorCodes.customerRequired) customerRequired = true;
      if (code == SaleErrorCodes.paidInvalid) paidInvalid = true;
      final index = _lineIndex(field);
      final problem = switch (code) {
        SaleErrorCodes.insufficientStock => SaleLineProblem.insufficientStock,
        SaleErrorCodes.belowCost => SaleLineProblem.belowCost,
        SaleErrorCodes.productNotFound => SaleLineProblem.productNotFound,
        SaleErrorCodes.invalidQuantity => SaleLineProblem.invalidQuantity,
        _ => null,
      };
      if (index != null && problem != null) {
        (lines[index] ??= {}).add(problem);
      }
    }
    return SaleRejectionModel(
      customerRequired: customerRequired,
      paidInvalid: paidInvalid,
      lines: lines,
      messages: error.fieldErrors,
    );
  }

  /// `lines.3.quantity` → 3.
  static int? _lineIndex(String field) {
    final parts = field.split('.');
    if (parts.length < 2 || parts.first != 'lines') return null;
    final index = int.tryParse(parts[1]);
    return index == null || index < 0 ? null : index;
  }
}

/// The machine codes of docs/api_contract.md (`POST /sales-invoices`).
abstract final class SaleErrorCodes {
  static const invalidSale = 'invalid_sale';
  static const rateChanged = 'rate_changed';
  static const customerRequired = 'customer_required';
  static const paidInvalid = 'paid_invalid';
  static const insufficientStock = 'insufficient_stock';
  static const belowCost = 'below_cost';
  static const productNotFound = 'product_not_found';
  static const invalidQuantity = 'invalid_quantity';
  static const customerNotFound = 'customer_not_found';
  static const noLines = 'no_lines';
}
