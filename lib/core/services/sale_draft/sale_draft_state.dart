import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_draft_state.freezed.dart';

/// What the seller tried when the server said no: picks the message
/// (a worker's `403` reads differently on a price edit and on a cancel).
/// [tier]: a line switched to its other price; [unit]: to another unit.
enum SaleAction { add, quantity, remove, customer, tier, unit, price, cancel }

/// The open sale: the server draft as it is now.
@freezed
sealed class SaleDraftState with _$SaleDraftState {
  /// No draft is shown: nobody opened the sale or added a product yet, or
  /// the last sale is done.
  const factory none() = SaleDraftNone;

  /// Opening or reloading the draft.
  const factory starting() = SaleDraftStarting;

  /// The server no longer has the draft (120 minutes passed, or it was
  /// cancelled elsewhere). Nothing new opens until the seller asks
  /// (ADR-0008, D2).
  const factory expired() = SaleDraftExpired;

  /// The draft could not be opened (offline, server down).
  const factory failure(ApiError error) = SaleDraftFailure;

  /// [invoice] is exactly what the server sent last; every total on the
  /// screen comes from it.
  const factory ready({
    required InvoiceModel invoice,

    /// A change is on its way to the server; editing waits for it.
    @Default(false) bool busy,

    /// The last change failed for lack of a connection: the sale is
    /// read-only until it is reloaded.
    @Default(false) bool offline,

    /// The last change the server refused, and what it was.
    ApiError? error,
    SaleAction? failedAction,

    /// Products the server refused more of because nothing is left, until
    /// their quantity changes or the draft is read again.
    @Default(<int>{}) Set<int> soldOut,
  }) = SaleDraftReady;

  const new _();
}

extension SaleDraftReadyX on SaleDraftReady {
  /// Changes can be sent now.
  bool get canEdit => !busy && !offline;
}
