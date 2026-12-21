import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'purchases_list_state.freezed.dart';

/// "فواتير الشراء" (admin), newest first. Every state carries the
/// [search] it belongs to.
@freezed
sealed class PurchasesListState with _$PurchasesListState {
  /// The first page of [search] is on its way (skeleton rows).
  const factory loading({@Default('') String search}) = PurchasesListLoading;

  /// [loadingMore]: the next page is on its way. [staleError]: the next
  /// page failed; the rows stay and a banner says why.
  const factory success({
    required List<PurchaseModel> purchases,
    required String search,
    required int page,
    required bool hasMore,
    @Default(false) bool loadingMore,
    ApiError? staleError,
  }) = PurchasesListSuccess;

  /// No purchases yet, or none match [search].
  const factory empty({required String search}) = PurchasesListEmpty;

  const factory failure({required ApiError error, required String search}) =
      PurchasesListFailure;

  const new _();

  @override
  String get search;
}
