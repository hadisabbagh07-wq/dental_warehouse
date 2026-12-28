import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'stock_count_state.freezed.dart';

/// The "تعديل الكمية" sheet (admin).
@freezed
sealed class StockCountState with _$StockCountState {
  /// [current] is the server's quantity the difference is counted from.
  /// [counted] and [other] are as typed. [changed]: [current] moved since
  /// the sheet opened, so the admin confirms again. [reasonMissing]: a save
  /// was tried without a reason.
  const factory editing({
    required int current,
    @Default(<StockPartModel>[]) List<StockPartModel> breakdown,
    @Default('') String counted,
    StockReason? reason,
    @Default('') String other,
    @Default(false) bool reasonMissing,
    @Default(false) bool changed,
    @Default(false) bool saving,
    ApiError? error,
  }) = StockCountEditing;

  /// Saved: the product's [quantity] on the server.
  const factory saved(int quantity) = StockCountSaved;
}

extension StockCountEditingX on StockCountEditing {
  /// A `StockCountError` code, once something wrong is typed.
  String? get countError => switch (StockCount.parse(counted)) {
    final Invalid<int?> bad => bad.errorsFor(StockCount.countField).first,
    Valid() => null,
  };

  /// Null until a valid count is typed.
  int? get difference => switch (StockCount.parse(counted)) {
    Valid(:final value?) => StockCount.difference(
      counted: value,
      current: current,
    ),
    _ => null,
  };

  bool get canSave => !saving && (difference ?? 0) != 0;
}
