import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/product_form/product_form_state.dart';

/// "إضافة منتج" (admin). Loads the category tree, validates locally first
/// (`ProductDraft`), then sends `POST /products` once: a failure is never
/// retried automatically (a retry could add the product twice). The cost
/// is typed once and never shown again.
class ProductFormCubit extends Cubit<ProductFormState> {
  new(
    this._catalog,
    this._writer,
    this._photos, {
    this.startCurrency = Currency.syp,
  }) : super(const ProductFormState.loading());

  final CatalogReader _catalog;
  final ProductsWriter _writer;
  final PhotoPicker _photos;

  /// The field (Laravel key) of the photo.
  static const photoField = 'image';

  /// Takes or chooses the product photo. Cancelling keeps the current
  /// one; a refused camera or library is an error under the photo.
  Future<void> pickPhoto(PhotoSource source) async {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    final result = await _photos.pick(source);
    if (isClosed) return;
    switch (result) {
      case PhotoPicked(:final photo):
        edit(photoField, (v) => v.copyWith(photo: photo));
      case PhotoPickCancelled():
        return;
      case PhotoPickDenied() || PhotoPickFailed():
        final now = state;
        if (now is! ProductFormEditing) return;
        emit(
          now.copyWith(
            fieldErrors: {
              ...now.fieldErrors,
              photoField: [
                if (result is PhotoPickDenied)
                  PhotoError.accessDenied
                else
                  PhotoError.failed,
              ],
            },
          ),
        );
    }
  }

  void removePhoto() => edit(photoField, (v) => v.copyWith(photo: null));

  /// The price currency the form starts with (the app's display currency).
  final Currency startCurrency;

  /// Loads the category tree (also "retry"). Keeps typed values.
  Future<void> load() async {
    final before = state;
    emit(const ProductFormState.loading());
    final result = await _catalog.categories();
    if (isClosed) return;
    final empty = ProductFormValues(currency: startCurrency);
    emit(switch (result) {
      Success(:final data) => switch (before) {
        final ProductFormEditing s => s.copyWith(categories: data),
        _ => ProductFormState.editing(
          categories: [
            for (final c in data)
              if (c.isActive) c,
          ],
          values: empty,
          initial: empty,
        ),
      },
      Failure(:final error) => ProductFormState.failure(error),
    });
  }

  /// A field changed: store the value and clear that field's errors.
  void edit(String field, ProductFormValues Function(ProductFormValues) f) {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    emit(
      s.copyWith(
        values: f(s.values),
        fieldErrors: {...s.fieldErrors}..remove(field),
        error: null,
      ),
    );
  }

  /// A new price currency: the typed prices stay as text and are checked
  /// again on save.
  void setCurrency(Currency currency) =>
      edit(ProductDraft.costField, (v) => v.copyWith(currency: currency));

  Future<void> submit() async {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    final v = s.values;
    final draft = ProductDraft.validate(
      name: v.name,
      categoryId: v.categoryId,
      currency: v.currency,
      costPrice: v.costPrice,
      firstPrice: v.firstPrice,
      secondPrice: v.secondPrice,
      productCode: v.productCode,
      barcode: v.barcode,
      manufacturer: v.manufacturer,
      description: v.description,
      initialStock: v.initialStock,
      minStockAlert: v.minStockAlert,
    );
    if (draft case Invalid(:final fieldErrors)) {
      emit(s.copyWith(fieldErrors: fieldErrors, error: null));
      return;
    }
    final valid = draft.valueOrNull!;
    emit(s.copyWith(submitting: true, fieldErrors: const {}, error: null));
    final result = await _writer.create(
      CreateProductRequest.fromDraft(valid, image: v.photo),
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(ProductFormState.saved(data));
      case Failure(:final error):
        final onFields =
            error.type == ApiErrorType.validation &&
            error.fieldErrors.isNotEmpty;
        emit(
          s.copyWith(
            submitting: false,
            fieldErrors: onFields ? error.fieldErrors : const {},
            error: onFields ? null : error,
          ),
        );
    }
  }
}
