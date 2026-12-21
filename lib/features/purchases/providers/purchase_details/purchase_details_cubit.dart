import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_details/purchase_details_state.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/purchases/providers/purchase_details/purchase_details_state.dart';

/// Purchase invoice [id] (`GET /purchases/{id}`, admin).
class PurchaseDetailsCubit extends Cubit<PurchaseDetailsState> {
  new(this._repo, this.id) : super(const PurchaseDetailsState.loading());

  final PurchasesRepo _repo;
  final int id;

  /// Loads the purchase (also "retry").
  Future<void> load() async {
    emit(const PurchaseDetailsState.loading());
    final result = await _repo.purchase(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => PurchaseDetailsState.success(data),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const PurchaseDetailsState.notFound(),
      Failure(:final error) => PurchaseDetailsState.failure(error),
    });
  }
}
