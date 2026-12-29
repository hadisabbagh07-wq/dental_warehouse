import 'package:dental_warehouse/core/data/models/product_unit_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'purchase_form_state.freezed.dart';

/// One purchase line as typed. A line is a product found by search
/// ([productId], [name]) or a [barcode] the server looks up. [key] tells
/// lines apart on screen; field errors use the line's position.
@freezed
abstract class PurchaseFormLine with _$PurchaseFormLine {
  const factory({
    required int key,
    required PriceNames labels,
    int? productId,
    String? barcode,
    String? name,
    String? productCode,

    /// The product's units; empty: a single unit, or a barcode the server
    /// will look up.
    @Default(<ProductUnitModel>[]) List<ProductUnitModel> units,

    /// The unit bought (`units[].id`).
    int? unitId,
    @Default('1') String quantity,
    @Default('') String unitCost,
    @Default('') String firstPrice,
    @Default('') String secondPrice,
  }) = _PurchaseFormLine;
}

extension PurchaseFormLineX on PurchaseFormLine {
  ProductUnitModel? get unit => units.where((u) => u.id == unitId).firstOrNull;
}

/// What the "فاتورة شراء جديدة" fields hold, as typed. Validation turns it
/// into a `PurchaseDraft` only on save.
@freezed
abstract class PurchaseFormValues with _$PurchaseFormValues {
  const factory({
    required Currency currency,
    @Default('') String supplierName,
    @Default('') String supplierInvoiceNumber,

    /// Null: today (the server's default).
    DateTime? purchasedAt,
    @Default(true) bool updateCostPrice,
    @Default('') String notes,
    @Default(<PurchaseFormLine>[]) List<PurchaseFormLine> lines,
  }) = _PurchaseFormValues;
}

/// The new purchase form (admin).
@freezed
sealed class PurchaseFormState with _$PurchaseFormState {
  /// [fieldErrors]: field (Laravel key, `items.N.unit_cost`) to local
  /// error codes or server messages. [error]: a save failure that belongs
  /// to no field.
  const factory editing({
    required PurchaseFormValues values,
    required PurchaseFormValues initial,
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,
    @Default(false) bool submitting,
    ApiError? error,
  }) = PurchaseFormEditing;

  /// Entered into stock; the page opens [purchase].
  const factory saved(PurchaseModel purchase) = PurchaseFormSaved;

  const new _();

  /// True when leaving would lose typed changes.
  bool get isDirty => switch (this) {
    PurchaseFormEditing(:final values, :final initial) => values != initial,
    _ => false,
  };
}
