import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_details_state.freezed.dart';

/// State of one invoice's page.
@freezed
sealed class InvoiceDetailsState with _$InvoiceDetailsState {
  const factory loading() = InvoiceDetailsLoading;

  /// [staleError]: a refresh failed; the invoice on screen stays.
  /// [returns]: the settled returns behind a reissue (of this invoice when
  /// it was replaced, or of the one it replaces).
  const factory success({
    required InvoiceModel invoice,
    @Default(<ReturnModel>[]) List<ReturnModel> returns,

    /// Items returned from this final invoice but not reissued yet.
    ReturnModel? pending,
    ApiError? staleError,
  }) = InvoiceDetailsSuccess;

  /// [ApiErrorType.notFound]: no such invoice. [ApiErrorType.permission]
  /// (`403`): another seller's invoice.
  const factory failure({required ApiError error}) = InvoiceDetailsFailure;
}
