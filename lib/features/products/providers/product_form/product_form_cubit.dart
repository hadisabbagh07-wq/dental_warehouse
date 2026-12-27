import 'package:dental_warehouse/core/data/models/product_image_model.dart';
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

  /// The field (Laravel key) of the photos.
  static const photoField = 'image';

  /// The most photos one product can have.
  static const int maxPhotos = ProductImageModel.maxPerProduct;

  /// Takes one photo, or chooses several, after the ones already there.
  /// Cancelling changes nothing; a refused camera or library is an error
  /// under the photos, and so are more photos than there is room for (the
  /// first ones that fit stay).
  Future<void> addPhotos(PhotoSource source) async {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    final room = maxPhotos - s.values.photos.length;
    if (room <= 0) return;
    final result = await _photos.pick(source, limit: room);
    if (isClosed) return;
    switch (result) {
      case PhotoPicked(:final photos):
        edit(
          photoField,
          (v) => v.copyWith(photos: [...v.photos, ...photos.take(room)]),
        );
        if (photos.length > room) _photoError(PhotoError.tooMany);
      case PhotoPickCancelled():
        return;
      case PhotoPickDenied():
        _photoError(PhotoError.accessDenied);
      case PhotoPickFailed():
        _photoError(PhotoError.failed);
    }
  }

  void _photoError(String code) {
    final s = state;
    if (s is! ProductFormEditing) return;
    emit(
      s.copyWith(
        fieldErrors: {
          ...s.fieldErrors,
          photoField: [code],
        },
      ),
    );
  }

  void removePhoto(int index) => edit(
    photoField,
    (v) => v.copyWith(photos: [...v.photos]..removeAt(index)),
  );

  /// Moves the photo at [from] so that it ends at [to]; 0 is the main one.
  void movePhoto(int from, int to) => edit(photoField, (v) {
    final photos = [...v.photos];
    photos.insert(to, photos.removeAt(from));
    return v.copyWith(photos: photos);
  });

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

  /// Checks the barcode first (when there is one): a barcode of another
  /// product is an error on its field and nothing is saved.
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
    if (valid.barcode case final barcode?) {
      final owner = await _writer.barcodeOwner(barcode);
      if (isClosed) return;
      switch (owner) {
        case Success(data: null):
          break;
        case Success(data: final other?):
          emit(
            s.copyWith(
              submitting: false,
              fieldErrors: {
                ProductDraft.barcodeField: [ProductDraftError.barcodeTaken],
              },
              barcodeOwner: other.name,
              error: null,
            ),
          );
          return;
        case Failure(:final error):
          emit(
            s.copyWith(submitting: false, fieldErrors: const {}, error: error),
          );
          return;
      }
    }
    final result = await _writer.create(
      CreateProductRequest.fromDraft(valid, images: v.photos),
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
