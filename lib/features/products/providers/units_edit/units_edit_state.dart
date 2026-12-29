import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'units_edit_state.freezed.dart';

/// "وحدات المنتج": the packaging units of one saved product.
@freezed
sealed class UnitsEditState with _$UnitsEditState {
  const factory loading() = UnitsEditLoading;

  const factory notFound() = UnitsEditNotFound;

  const factory failure(ApiError error) = UnitsEditFailure;

  /// [options]: the units of measure to choose from. [fieldErrors]: field
  /// (`units.1.factor`) to local error codes or server messages. [error]: a
  /// save failure that belongs to no field.
  const factory editing({
    required ProductModel product,
    required List<UnitModel> options,
    required UnitsDraft draft,
    required UnitsDraft initial,
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,
    @Default(false) bool saving,
    ApiError? error,
  }) = UnitsEditEditing;

  const factory saved(ProductModel product) = UnitsEditSaved;

  const new _();

  /// True when leaving would lose typed changes.
  bool get isDirty => switch (this) {
    UnitsEditEditing(:final draft, :final initial) => draft != initial,
    _ => false,
  };
}
