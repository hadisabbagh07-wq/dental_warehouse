import 'package:dental_warehouse/core/logic/business/invoice/return_settlement.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_return_state.freezed.dart';

/// What failed last on the return screen (picks the message).
enum ReturnAction { returnItem, reissue }

/// The return of one invoice: tap lines back (each tap is saved on the
/// server at once), choose the settlement, then reissue.
@freezed
sealed class SaleReturnState with _$SaleReturnState {
  const factory loading() = SaleReturnLoading;

  /// The invoice (or its returns) could not be read.
  const factory failure({required ApiError error}) = SaleReturnFailure;

  const factory ready({
    required InvoiceModel invoice,

    /// The return tapped so far, waiting for the reissue (`deferred`).
    ReturnModel? pending,

    /// How many of each line (by item id) to return; the default is one
    /// (a return is saved at once and can't be undone).
    @Default(<int, int>{}) Map<int, int> quantities,

    /// The line being returned right now.
    int? busyItem,
    @Default(ReturnSettlement.storeCredit) ReturnSettlement settlement,
    @Default(MoneyCurrency.syp) MoneyCurrency refundCurrency,
    @Default(PaymentMethod.cash) PaymentMethod refundMethod,
    @Default(false) bool reissuing,
    ApiError? error,
    ReturnAction? failedAction,

    /// The product scanned last; its line is shown first.
    ({int id, String name, int? unitId})? scanned,
  }) = SaleReturnReady;

  /// Reissued: [invoice] is the new invoice (the old one is `replaced`).
  const factory done({required InvoiceModel invoice}) = SaleReturnDone;
}

extension SaleReturnReadyX on SaleReturnReady {
  bool get busy => busyItem != null || reissuing;

  /// A walk-in sale has no one to hold store credit: refund only.
  bool get storeCreditAllowed => invoice.customer != null;

  /// How many of [item] the next tap returns (and the confirm shows).
  int quantityOf(InvoiceItemModel item) => quantities[item.id] ?? 1;

  /// The scanned line first, so it is on screen; the rest as sold.
  List<InvoiceItemModel> get lines {
    final found = scannedLine;
    return [
      ?found,
      for (final i in invoice.items)
        if (i.productId == scanned?.id && i.id != found?.id) i,
      ...invoice.items.where((i) => i.productId != scanned?.id),
    ];
  }

  /// The scanned product's line, the one in the scanned unit first; null
  /// when the product is not on this invoice.
  InvoiceItemModel? get scannedLine {
    final found = invoice.items.where((i) => i.productId == scanned?.id);
    return found.where((i) => i.productUnitId == scanned?.unitId).firstOrNull ??
        found.firstOrNull;
  }

  bool get canReissue => pending != null && !busy;

  /// The invoice's debt takes the whole return: nothing to choose.
  bool get coveredByDebt => switch (pending) {
    final p? => returnCoveredByDebt(
      returnedUsd: p.total.usd,
      dueUsd: invoice.payment.due.usd,
    ),
    null => false,
  };
}
