import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One product's details. The product carries its category (and parent)
/// and the four server prices; the page shows the ones of its price group.
/// There is no cost price for any role.
class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  new(this._reader, this.id) : super(const ProductDetailsState.initial());

  final CatalogReader _reader;
  final int id;

  /// Loads (or retries) the product.
  Future<void> load() async {
    emit(const ProductDetailsState.loading());
    final result = await _reader.product(id);
    if (isClosed) return;
    emit(switch (result) {
      Success(:final data) => ProductDetailsState.success(product: data),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const ProductDetailsState.notFound(),
      Failure(:final error) => ProductDetailsState.failure(error),
    });
  }
}
