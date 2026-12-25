import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/home/data/models/daily_sales_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'daily_sales_state.freezed.dart';

/// Today's sales on the home screen.
@freezed
sealed class DailySalesState with _$DailySalesState {
  /// Nothing to show yet: the first load, or a retry after a failure.
  const factory loading() = DailySalesLoading;

  /// [staleError]: the last reload failed; the figures stay and a banner
  /// says why.
  const factory success(DailySalesModel report, {ApiError? staleError}) =
      DailySalesSuccess;

  /// Nobody sold anything today (for a worker: they did not).
  const factory empty({ApiError? staleError}) = DailySalesEmpty;

  const factory failure(ApiError error) = DailySalesFailure;
}
