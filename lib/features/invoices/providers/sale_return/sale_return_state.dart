import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_return_state.freezed.dart';

/// The return of goods from one saved sale.
@freezed
sealed class SaleReturnState with _$SaleReturnState {
  const factory loading() = SaleReturnLoading;

  /// The invoice could not be read.
  const factory loadFailure({required ApiError error}) = SaleReturnLoadFailure;

  /// Picking quantities. [quantities]: line id → how many come back (only
  /// lines above 0). [settled]: the breakdown, null while nothing is
  /// picked. [error]: the last confirm failed (an over-return means the
  /// invoice changed under us and was reloaded).
  const factory ready({
    required InvoiceDetailsModel details,
    required String idempotencyKey,
    @Default({}) Map<int, int> quantities,
    ReturnSettled? settled,
    @Default(false) bool saving,
    ApiError? error,
  }) = SaleReturnReady;

  /// Saved: the return receipt comes next.
  const factory done({
    required SaleReturnModel saved,
    required InvoiceDetailsModel details,
  }) = SaleReturnDone;
}
