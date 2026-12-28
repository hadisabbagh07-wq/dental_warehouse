import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/validation/product_draft.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/barcode_edit/barcode_edit_state.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/barcode_edit/barcode_edit_state.dart';

/// Sets or removes the barcode of [product], or of its [unit] (null: the
/// product itself, which is also its base unit). A barcode is looked up on
/// the server first and not saved when anything else uses it.
class BarcodeEditCubit extends Cubit<BarcodeEditState> {
  new(this._writer, this._editor, this.product, {this.unit})
    : super(const BarcodeEditState.editing());

  final ProductsWriter _writer;
  final ProductEditor _editor;
  final ProductModel product;
  final ProductUnitModel? unit;

  /// The barcode when the sheet opened.
  String? get current => unit == null ? product.barcode : unit!.barcode;

  bool canSave(String text) {
    final barcode = ProductDraft.cleanBarcode(text);
    return barcode != null && barcode != current;
  }

  /// The text changed: the last refusal is no longer about it.
  void edited() {
    if (state case BarcodeEditEditing(saving: false)) {
      emit(const BarcodeEditState.editing());
    }
  }

  Future<void> save(String text) async {
    if (!_idle || !canSave(text)) return;
    final barcode = ProductDraft.cleanBarcode(text)!;
    emit(const BarcodeEditState.editing(saving: true));
    final owner = await _writer.barcodeOwner(barcode);
    if (isClosed) return;
    switch (owner) {
      case Success(:final data):
        final name = data == null ? null : _takenBy(data, barcode);
        if (name != null) return emit(BarcodeEditState.editing(owner: name));
      case Failure(:final error):
        return emit(BarcodeEditState.editing(error: error));
    }
    await _send(barcode);
  }

  Future<void> delete() async {
    if (!_idle || current == null) return;
    emit(const BarcodeEditState.editing(saving: true));
    await _send(null);
  }

  bool get _idle => switch (state) {
    BarcodeEditEditing(:final saving) => !saving,
    BarcodeEditSaved() => false,
  };

  Future<void> _send(String? barcode) async {
    final result = await _editor.setBarcode(
      product.id,
      barcode,
      unitId: unit?.unitId,
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(BarcodeEditState.saved(data));
      case Failure(:final error):
        // `barcode`, or `units.2.barcode` for a unit.
        final refused = error.fieldErrors.entries
            .where((e) => e.key.split('.').last == ProductDraft.barcodeField)
            .firstOrNull;
        emit(
          refused == null
              ? BarcodeEditState.editing(error: error)
              : BarcodeEditState.editing(fieldError: refused.value.first),
        );
    }
  }

  /// The name of what uses [barcode] on [owner], the unit in brackets when
  /// the product has several; null when it is what this sheet edits.
  String? _takenBy(ProductModel owner, String barcode) {
    final holder = owner.units.where((u) => u.barcode == barcode).firstOrNull;
    final sameTarget = unit == null
        ? holder == null || holder.isBase
        : holder == null || holder.unitId == unit!.unitId;
    if (owner.id == product.id && sameTarget) return null;
    return holder == null ? owner.name : '${owner.name} (${holder.name})';
  }
}
