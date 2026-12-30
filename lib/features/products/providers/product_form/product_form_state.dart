import 'package:dental_warehouse/core/constants/design/k_price_labels.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'product_form_state.freezed.dart';

/// What the "إضافة منتج" fields hold, as typed. Validation turns it into a
/// `ProductDraft` only on save.
@freezed
abstract class ProductFormValues with _$ProductFormValues {
  const factory({
    required Currency currency,
    @Default('') String name,
    int? categoryId,
    @Default('') String costPrice,
    @Default('') String firstPrice,
    @Default('') String secondPrice,
    @Default('') String productCode,
    @Default('') String barcode,
    @Default('') String manufacturer,
    @Default('') String description,
    @Default('') String initialStock,
    @Default('') String minStockAlert,

    /// The packaging units; empty: a single unit.
    @Default(UnitsDraft()) UnitsDraft units,

    /// What is printed on the box, as typed.
    @Default(<String>[]) List<String> recognitionTexts,

    /// Optional photos in display order, uploaded with the product. The
    /// first is the main one.
    @Default(<PickedPhoto>[]) List<PickedPhoto> photos,
  }) = _ProductFormValues;
}

/// The add-product form (admin).
@freezed
sealed class ProductFormState with _$ProductFormState {
  /// The category tree is loading.
  const factory loading() = ProductFormLoading;

  /// The category tree could not be loaded.
  const factory failure(ApiError error) = ProductFormFailure;

  /// The form. [fieldErrors]: field (Laravel key) to local error codes or
  /// server messages. [error]: a save failure that belongs to no field.
  const factory editing({
    required List<CategoryTreeModel> categories,
    required ProductFormValues values,
    required ProductFormValues initial,
    @Default(<String, List<String>>{}) Map<String, List<String>> fieldErrors,
    @Default(false) bool submitting,

    /// The product that already uses the typed barcode, when the barcode's
    /// error is `ProductDraftError.barcodeTaken`.
    String? barcodeOwner,

    /// The units of measure, read when "إضافة وحدات" is tapped; null until
    /// then, and the units' fields stay hidden.
    List<UnitModel>? unitOptions,
    @Default(false) bool loadingUnits,
    ApiError? unitsError,
    ApiError? error,
  }) = ProductFormEditing;

  /// Saved; the page opens [product].
  const factory saved(ProductModel product) = ProductFormSaved;

  const new _();

  /// True when leaving would lose typed changes.
  bool get isDirty => switch (this) {
    ProductFormEditing(:final values, :final initial) => values != initial,
    _ => false,
  };
}

extension ProductFormEditingX on ProductFormEditing {
  /// The chosen category with its main category: `(main, sub)`; `sub` is
  /// null when a main category itself is chosen.
  ({CategoryTreeModel main, CategoryTreeModel? sub})? get chosen {
    final id = values.categoryId;
    if (id == null) return null;
    for (final main in categories) {
      if (main.id == id) return (main: main, sub: null);
      for (final sub in main.subcategories) {
        if (sub.id == id) return (main: main, sub: sub);
      }
    }
    return null;
  }

  /// The names of the two prices: the chosen category's own from
  /// the server, then its main category's, then by main key.
  /// Null until a category is chosen (the price fields wait for it).
  PriceNames? get priceLabels {
    final c = chosen;
    if (c == null) return null;
    return priceLabelsFor(
      key: c.main.key,
      parentKey: null,
      table: KPriceLabels.byMainKey,
      own: c.sub?.serverPriceLabels,
      parent: c.main.serverPriceLabels,
    );
  }
}
