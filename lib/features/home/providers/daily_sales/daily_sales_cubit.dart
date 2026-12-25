import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_state.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_state.dart';

/// Today's sales. [load] serves the first load, the pull, the retry and
/// every return to the home screen: figures on screen stay until the new
/// ones arrive.
class DailySalesCubit extends Cubit<DailySalesState> {
  new(this._repo) : super(const DailySalesState.loading());

  final DailySalesRepo _repo;

  /// Only the newest request may change the state.
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    if (state is DailySalesFailure) emit(const DailySalesState.loading());
    final result = await _repo.today();
    if (isClosed || request != _request) return;
    emit(switch ((result, state)) {
      (Success(:final data), _) when data.total.invoicesCount == 0 =>
        const DailySalesState.empty(),
      (Success(:final data), _) => DailySalesState.success(data),
      (Failure(:final error), final DailySalesSuccess s) => s.copyWith(
        staleError: error,
      ),
      (Failure(:final error), DailySalesEmpty()) => DailySalesState.empty(
        staleError: error,
      ),
      (Failure(:final error), _) => DailySalesState.failure(error),
    });
  }
}
