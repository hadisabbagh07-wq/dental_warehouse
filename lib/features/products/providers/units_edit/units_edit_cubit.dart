import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_input.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/business/validation/units_draft.dart';
import 'package:dental_warehouse/core/logic/business/validation/validated.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/unit_model.dart';
import 'package:dental_warehouse/features/products/providers/units_edit/units_edit_state.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/unit_barcodes.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/units_edit/units_edit_state.dart';

/// Defines the units of a saved product (admin): the base one and up to two
/// bigger ones. The whole list is saved at once; a barcode is looked up on
/// the server first and nothing is saved when another product uses it.
class UnitsEditCubit extends Cubit<UnitsEditState> {
  new(this._editor, this._units, this._writer, this.id)
    : super(const UnitsEditState.loading());

  final ProductEditor _editor;
  final UnitsReader _units;
  final ProductsWriter _writer;
  final int id;

  /// Reads the product and the units of measure (also "retry").
  Future<void> load() async {
    emit(const UnitsEditState.loading());
    final (latest, units) = await (_editor.latest(id), _units.units()).wait;
    if (isClosed) return;
    emit(switch ((latest, units)) {
      (Failure(:final error), _) when error.type == ApiErrorType.notFound =>
        const UnitsEditState.notFound(),
      (Failure(:final error), _) ||
      (_, Failure(:final error)) => UnitsEditState.failure(error),
      (Success(data: final product), Success(data: final active)) => _editing(
        product,
        active,
      ),
    });
  }

  static UnitsEditState _editing(ProductModel product, List<UnitModel> active) {
    final draft = _draftOf(product);
    final known = {for (final u in active) u.id};
    return UnitsEditState.editing(
      product: product,
      // A unit hidden in the dashboard stays while the product uses it.
      options: [
        ...active,
        for (final u in product.units)
          if (!known.contains(u.unitId))
            UnitModel(id: u.unitId, name: u.name, isActive: false),
      ],
      draft: draft,
      initial: draft,
    );
  }

  static UnitsDraft _draftOf(ProductModel product) {
    final currency = currencyOf(product);
    String price(ProductUnitModel unit, PriceTier tier) =>
        switch (unit.priceOf(tier)) {
          final pair? => AmountInput.formatValue(pair.inCurrency(currency)),
          null => '',
        };
    return UnitsDraft(
      base: product.baseUnit?.unitId,
      extra: [
        for (final (i, unit) in product.extraUnits.indexed)
          UnitRow(
            key: i,
            unitId: unit.unitId,
            factor: '${unit.factor}',
            firstPrice: price(unit, PriceTier.first),
            secondPrice: price(unit, PriceTier.second),
            barcode: unit.barcode ?? '',
          ),
      ],
    );
  }

  /// The currency the product's prices are typed in.
  static Currency currencyOf(ProductModel product) =>
      product.priceCurrency ?? Currency.usd;

  /// The units changed; [field] (null: rows moved) loses its error.
  void edit(UnitsDraft draft, {String? field}) {
    final s = state;
    if (s is! UnitsEditEditing || s.saving) return;
    emit(
      s.copyWith(
        draft: draft,
        fieldErrors: field == null
            ? const {}
            : ({...s.fieldErrors}..remove(field)),
        error: null,
      ),
    );
  }

  Future<void> save() async {
    final s = state;
    if (s is! UnitsEditEditing || s.saving || !s.isDirty) return;
    final valid = s.draft.validate(
      currency: currencyOf(s.product),
      productBarcode: s.product.barcode,
    );
    final units = valid.valueOrNull;
    if (units == null) {
      emit(s.copyWith(fieldErrors: valid.errors, error: null));
      return;
    }
    final saving = s.copyWith(saving: true, fieldErrors: const {}, error: null);
    emit(saving);
    final taken = await takenUnitBarcodes(_writer, units, productId: id);
    if (isClosed) return;
    switch (taken) {
      case Success(:final data) when data.isNotEmpty:
        return emit(saving.copyWith(saving: false, fieldErrors: data));
      case Failure(:final error):
        return emit(saving.copyWith(saving: false, error: error));
      case Success():
        break;
    }
    final result = await _editor.setUnits(id, units);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => UnitsEditState.saved(data),
      Failure(:final error) => saving.copyWith(
        saving: false,
        fieldErrors: _unitFields(error),
        error: _unitFields(error).isEmpty ? error : null,
      ),
    });
  }

  /// The server's errors that have a field on this screen.
  static Map<String, List<String>> _unitFields(ApiError error) => {
    for (final e in error.fieldErrors.entries)
      if (e.key.startsWith('units.')) e.key: e.value,
  };
}
