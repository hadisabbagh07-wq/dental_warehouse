import 'package:dental_warehouse/core/data/models/product_image_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_texts.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/features/products/data/requests/create_product_request.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/unit_barcodes.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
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
    this._photos,
    this._units, {
    this.startCurrency = Currency.syp,
  }) : super(const ProductFormState.loading());

  final CatalogReader _catalog;
  final ProductsWriter _writer;
  final PhotoPicker _photos;
  final UnitsReader _units;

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

  /// "إضافة وحدات" (also "retry"): reads the units of measure and opens the
  /// fields.
  Future<void> addUnits() async {
    final s = state;
    if (s is! ProductFormEditing || s.submitting || s.loadingUnits) return;
    emit(s.copyWith(loadingUnits: true, unitsError: null));
    final result = await _units.units();
    final now = state;
    if (isClosed || now is! ProductFormEditing) return;
    emit(switch (result) {
      Success(:final data) => now.copyWith(
        loadingUnits: false,
        unitOptions: data,
      ),
      Failure(:final error) => now.copyWith(
        loadingUnits: false,
        unitsError: error,
      ),
    });
  }

  /// The units changed; [field] (null: a row came or went) loses its error.
  void setUnits(UnitsDraft units, {String? field}) {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    emit(
      s.copyWith(
        values: s.values.copyWith(units: units),
        fieldErrors: {
          for (final e in s.fieldErrors.entries)
            if (field == null ? !e.key.startsWith('units.') : e.key != field)
              e.key: e.value,
        },
        error: null,
      ),
    );
  }

  /// The texts printed on the box; they lose their error.
  void setRecognitionTexts(List<String> texts) {
    final s = state;
    if (s is! ProductFormEditing || s.submitting) return;
    emit(
      s.copyWith(
        values: s.values.copyWith(recognitionTexts: texts),
        fieldErrors: {
          for (final e in s.fieldErrors.entries)
            if (!RecognitionTexts.isField(e.key)) e.key: e.value,
        },
        error: null,
      ),
    );
  }

  /// "بدون وحدات": the product is sold in a single unit.
  void removeUnits() {
    setUnits(const UnitsDraft());
    if (state case final ProductFormEditing s when !s.submitting) {
      emit(s.copyWith(unitOptions: null));
    }
  }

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
    final units = v.units.validate(
      currency: v.currency,
      productBarcode: ProductDraft.cleanBarcode(v.barcode),
    );
    final valid = draft.valueOrNull;
    final definitions = units.valueOrNull;
    if (valid == null || definitions == null) {
      emit(
        s.copyWith(
          fieldErrors: {...draft.errors, ...units.errors},
          error: null,
        ),
      );
      return;
    }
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
    final taken = await takenUnitBarcodes(_writer, definitions);
    if (isClosed) return;
    switch (taken) {
      case Success(:final data) when data.isNotEmpty:
        emit(s.copyWith(submitting: false, fieldErrors: data, error: null));
        return;
      case Failure(:final error):
        emit(
          s.copyWith(submitting: false, fieldErrors: const {}, error: error),
        );
        return;
      case Success():
        break;
    }
    final result = await _writer.create(
      CreateProductRequest.fromDraft(
        valid,
        images: v.photos,
        units: definitions,
        recognitionTexts: RecognitionTexts.clean(v.recognitionTexts),
      ),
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
