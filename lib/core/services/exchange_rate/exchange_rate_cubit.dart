import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_state.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_state.dart';

/// The current SYP/USD rate, app-wide (a lazy singleton provided at the
/// top). Screens with prices call [ensureLoaded]; a rate already shown is
/// kept if a later refresh fails.
class ExchangeRateCubit extends Cubit<ExchangeRateState> {
  new(this._repo) : super(const ExchangeRateState.initial());

  final ExchangeRateRepo _repo;

  /// Loads unless a rate is shown or a load is running.
  Future<void> ensureLoaded() async {
    if (state is ExchangeRateReady || state is ExchangeRateLoading) return;
    await load();
  }

  Future<void> load() async {
    final shown = state;
    if (shown is! ExchangeRateReady) emit(const ExchangeRateState.loading());
    final result = await _repo.current();
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(ExchangeRateState.ready(data));
      case Failure(:final error) when shown is! ExchangeRateReady:
        emit(ExchangeRateState.unavailable(error));
      case Failure():
        break;
    }
  }
}
