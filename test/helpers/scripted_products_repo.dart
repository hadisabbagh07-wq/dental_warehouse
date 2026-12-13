import 'dart:async';

import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';

// The old catalog interface, still used by the sale and the scanner until
// they move to `CatalogReader` (PRs 37 and 39).

/// The in-memory catalog with switches for the screen states: [failure]
/// fails every call, [gate] holds every call, and [cachedAt] marks
/// answers as coming from the device cache (offline).
final class ScriptedProductsRepo implements ProductsReader, CatalogFiltersRepo {
  new(this.inner);

  final FakeProductsRepo inner;
  ApiError? failure;
  Completer<void>? gate;
  DateTime? cachedAt;

  Future<ApiResult<T>> _run<T>(Future<ApiResult<T>> Function() call) async {
    if (gate case final g?) await g.future;
    if (failure case final f?) return Failure(f);
    return await call();
  }

  @override
  Future<ApiResult<ProductPageModel>> list(CatalogQueryModel query) =>
      _run(() async {
        final result = await inner.list(query);
        return switch (result) {
          Success(:final data) => Success(data.copyWith(cachedAt: cachedAt)),
          Failure() => result,
        };
      });

  @override
  Future<ApiResult<ProductModel>> get(ProductId id) =>
      _run(() => inner.get(id));

  @override
  Future<ApiResult<ProductModel>> byCode(ProductCode code) =>
      _run(() => inner.byCode(code));

  @override
  Future<ApiResult<CatalogFiltersModel>> filters() => _run(inner.filters);
}
