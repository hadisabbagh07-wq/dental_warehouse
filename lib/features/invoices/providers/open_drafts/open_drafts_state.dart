import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'open_drafts_state.freezed.dart';

/// The seller's open drafts, newest first.
@freezed
sealed class OpenDraftsState with _$OpenDraftsState {
  const factory loading() = OpenDraftsLoading;

  /// [openingId]: the draft being opened; the rows wait for it.
  /// [staleError]: a refresh failed; the rows on screen stay and a banner
  /// says why.
  const factory success({
    required List<InvoiceModel> drafts,
    int? openingId,
    ApiError? staleError,
  }) = OpenDraftsSuccess;

  const factory empty() = OpenDraftsEmpty;

  const factory failure({required ApiError error}) = OpenDraftsFailure;

  const new _();
}
