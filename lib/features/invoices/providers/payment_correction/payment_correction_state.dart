import 'package:dental_warehouse/core/logic/business/invoice/payment_plan.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/returns/payment_correction.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'payment_correction_state.freezed.dart';

/// The Admin's payment-type correction of one saved sale.
@freezed
sealed class PaymentCorrectionState with _$PaymentCorrectionState {
  const factory loading() = PaymentCorrectionLoading;

  const factory loadFailure({required ApiError error}) =
      PaymentCorrectionLoadFailure;

  /// Editing. [after]: the new payment's paid and debt (or why it is
  /// invalid), for the before/after card. [result]: what
  /// `PaymentCorrection.apply` says about the whole correction, reason
  /// included. [showErrors]: "حفظ التصحيح" was tapped, so missing fields
  /// now say so.
  const factory ready({
    required InvoiceDetailsModel details,
    required String idempotencyKey,
    required PaymentType type,
    required PaymentResult after,
    required CorrectionResult result,
    @Default('') String paidText,
    Money? paid,
    String? paidError,
    @Default('') String reason,
    @Default(false) bool showErrors,
    @Default(false) bool saving,
    ApiError? error,
  }) = PaymentCorrectionReady;

  /// Saved: the invoice as it stands now.
  const factory done({required InvoiceDetailsModel details}) =
      PaymentCorrectionDone;
}
