import 'package:dental_warehouse/core/logic/business/invoice/invoice_calculator.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_rejection_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sale_draft_state.freezed.dart';

/// The open sale on the new-sale screen.
@freezed
sealed class SaleDraftState with _$SaleDraftState {
  /// Reading the saved draft or fetching the rate to lock.
  const factory starting() = SaleDraftStarting;

  /// No rate to lock (offline with nothing cached, or the server failed):
  /// a sale cannot be priced. Retry with `start`.
  const factory failure(ApiError error) = SaleDraftFailure;

  const factory ready({
    required SaleDraftModel draft,

    /// Every figure of `draft`, from `InvoiceCalculator`.
    required InvoiceTotals totals,

    /// The draft came back from the device after a restart.
    @Default(false) bool restored,

    /// The locked rate was the last one saved on the device (offline).
    @Default(false) bool rateFromCache,

    /// The server's last refusal, marking lines until the draft changes.
    SaleRejectionModel? rejection,
  }) = SaleDraftReady;
}
