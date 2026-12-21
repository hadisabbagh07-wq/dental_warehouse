import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'purchase_details_state.freezed.dart';

/// One purchase invoice with its lines (admin). No amounts.
@freezed
sealed class PurchaseDetailsState with _$PurchaseDetailsState {
  const factory loading() = PurchaseDetailsLoading;

  const factory success(PurchaseModel purchase) = PurchaseDetailsSuccess;

  /// No purchase with this id.
  const factory notFound() = PurchaseDetailsNotFound;

  const factory failure(ApiError error) = PurchaseDetailsFailure;
}
