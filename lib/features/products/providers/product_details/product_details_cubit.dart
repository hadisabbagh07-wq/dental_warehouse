import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One product's details. Wholesale is in the product only when the server
/// sent it (users with `viewWholesalePrice`); the page decides nothing else.
class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  new(this._products, this._filters, this.id)
    : super(const ProductDetailsState.initial());

  final ProductsReader _products;
  final CatalogFiltersRepo _filters;
  final ProductId id;

  /// Loads (or retries) the product, with its category and brand names.
  Future<void> load() async {
    emit(const ProductDetailsState.loading());
    final (product, filters) = await (
      _products.get(id),
      _filters.filters(),
    ).wait;
    if (isClosed) return;
    emit(switch (product) {
      Success(:final data) => ProductDetailsState.success(
        product: data,
        category: switch (filters) {
          Success(data: final f) =>
            f.categories.where((c) => c.id == data.categoryId).firstOrNull,
          Failure() => null,
        },
        brand: switch (filters) {
          Success(data: final f) =>
            f.brands.where((b) => b.id == data.brandId).firstOrNull,
          Failure() => null,
        },
      ),
      Failure(:final error) when error.type == ApiErrorType.notFound =>
        const ProductDetailsState.notFound(),
      Failure(:final error) => ProductDetailsState.failure(error),
    });
  }

  /// Shows or hides the cost price (only when there is one to show).
  void toggleCost() {
    if (state case final ProductDetailsSuccess s
        when s.product.prices.wholesale != null) {
      emit(s.copyWith(costVisible: !s.costVisible));
    }
  }

  /// Hides the cost price: the page was left (another tab, the app in the
  /// background) or is closing.
  void hideCost() {
    if (state case final ProductDetailsSuccess s when s.costVisible) {
      emit(s.copyWith(costVisible: false));
    }
  }
}
