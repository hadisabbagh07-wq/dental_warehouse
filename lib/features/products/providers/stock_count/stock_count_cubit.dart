import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/stock/stock_count.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/stock_count/stock_count_state.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'package:dental_warehouse/features/products/providers/stock_count/stock_count_state.dart';

/// "تعديل الكمية" (admin): the counted quantity becomes one signed stock
/// movement. The stock is read again just before it is sent, because a sale
/// since the sheet opened would make the difference wrong; that also makes a
/// second try after a lost answer safe.
class StockCountCubit extends Cubit<StockCountState> {
  new(this._editor, ProductModel product)
    : _productId = product.id,
      super(
        StockCountState.editing(
          current: product.stockQuantity,
          breakdown: product.stockBreakdown,
        ),
      );

  final ProductEditor _editor;
  final int _productId;

  void setCounted(String text) =>
      _edit((s) => s.copyWith(counted: text, error: null));

  void setReason(StockReason reason) => _edit(
    (s) => s.copyWith(reason: reason, reasonMissing: false, error: null),
  );

  void setOther(String text) =>
      _edit((s) => s.copyWith(other: text, reasonMissing: false, error: null));

  void _edit(StockCountEditing Function(StockCountEditing) change) {
    if (state case final StockCountEditing s when !s.saving) emit(change(s));
  }

  Future<void> save() async {
    final s = state;
    if (s is! StockCountEditing || !s.canSave) return;
    final note = s.reason?.noteWith(s.other);
    if (note == null) return emit(s.copyWith(reasonMissing: true));
    emit(s.copyWith(saving: true, error: null));
    final latest = await _editor.latest(_productId);
    if (isClosed) return;
    switch (latest) {
      case Failure(:final error):
        return emit(s.copyWith(error: error));
      case Success(:final data) when data.stockQuantity != s.current:
        return emit(
          s.copyWith(
            current: data.stockQuantity,
            breakdown: data.stockBreakdown,
            changed: true,
            error: null,
          ),
        );
      case Success():
        break;
    }
    final result = await _editor.adjustStock(
      _productId,
      difference: s.difference!,
      note: note,
    );
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => StockCountState.saved(data),
      Failure(:final error) => s.copyWith(error: error),
    });
  }
}
