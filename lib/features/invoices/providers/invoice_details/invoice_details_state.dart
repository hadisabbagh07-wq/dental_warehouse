import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'invoice_details_state.freezed.dart';

/// State of one saved invoice's page.
@freezed
sealed class InvoiceDetailsState with _$InvoiceDetailsState {
  const factory loading() = InvoiceDetailsLoading;

  /// [staleError]: a refresh failed; the invoice on screen stays.
  const factory success({
    required InvoiceDetailsModel details,
    ApiError? staleError,
  }) = InvoiceDetailsSuccess;

  /// [ApiErrorType.notFound] means the invoice does not exist.
  const factory failure({required ApiError error}) = InvoiceDetailsFailure;
}
