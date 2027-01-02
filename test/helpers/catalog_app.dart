import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/data/models/category_tree_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/products/data/models/products_page_model.dart';
import 'package:dental_warehouse/features/products/data/requests/products_query_request.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'test_app.dart';

/// The in-memory Laravel catalog with switches for the screen states:
/// [failure] fails every call, [gate] holds every call, and [cachedAt]
/// marks pages as coming from the device cache (offline).
final class ScriptedCatalogRepo implements CatalogReader {
  new(this.inner);

  final FakeCatalogRepo inner;
  ApiError? failure;
  Completer<void>? gate;
  DateTime? cachedAt;

  /// Products that sold out after the lists were read: [product] and
  /// [byCode] answer them with no stock.
  final Set<int> soldOut = {};

  /// The category tree, when not the fake catalog's.
  List<CategoryTreeModel>? tree;

  /// Products each page says it could not read.
  int unreadable = 0;

  /// Every products query, in order.
  final List<ProductsQueryRequest> queries = [];

  Future<ApiResult<T>> _run<T>(Future<ApiResult<T>> Function() call) async {
    if (gate case final g?) await g.future;
    if (failure case final f?) return Failure(f);
    return await call();
  }

  @override
  Future<ApiResult<ProductsPageModel>> products(ProductsQueryRequest query) {
    queries.add(query);
    return _run(() async {
      final result = await inner.products(query);
      return switch (result) {
        Success(:final data) => Success(
          ProductsPageModel(
            items: data.items,
            pagination: data.pagination,
            cachedAt: cachedAt,
            unreadable: unreadable,
          ),
        ),
        Failure() => result,
      };
    });
  }

  /// Every type-ahead text, in order.
  final List<String> searches = [];

  /// The price tier each search asked for.
  final List<PriceTier> searchTiers = [];

  @override
  Future<ApiResult<ProductHitsModel>> search(
    String text, {
    int limit = 20,
    PriceTier tier = PriceTier.first,
  }) {
    searches.add(text);
    searchTiers.add(tier);
    return _run(() async {
      final result = await inner.search(text, limit: limit, tier: tier);
      return switch (result) {
        Success(:final data) => Success(
          ProductHitsModel(data.hits, cachedAt: cachedAt),
        ),
        Failure() => result,
      };
    });
  }

  @override
  Future<ApiResult<ProductModel>> product(int id) =>
      _run(() async => _withStock(await inner.product(id)));

  ApiResult<ProductModel> _withStock(ApiResult<ProductModel> result) =>
      switch (result) {
        Success(:final data) when soldOut.contains(data.id) => Success(
          ProductModel.fromJson({...data.toJson(), 'stock_quantity': 0}),
        ),
        _ => result,
      };

  @override
  Future<ApiResult<ProductModel>> byCode(String code) =>
      _run(() async => _withStock(await inner.byCode(code)));

  @override
  Future<ApiResult<List<CategoryTreeModel>>> categories() => _run(
    () async => switch (tree) {
      final tree? => Success(tree),
      null => await inner.categories(),
    },
  );

  @override
  Future<List<String>> manufacturers() => inner.manufacturers();
}

/// Pumps the app signed in with [token] on the Products tab, over a
/// [ScriptedCatalogRepo].
Future<ScriptedCatalogRepo> pumpCatalogApp(
  WidgetTester tester, {
  String token = workerToken,
  String location = '/products',
  List<ProductModel>? seed,
  bool dark = false,
  double textScale = 1,
  Currency currency = Currency.syp,
  void Function(ScriptedCatalogRepo repo)? setup,
  ProductEditor? editor,
}) async {
  tester.usePhoneScreen();
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final harness = AuthHarness(token: token);
  final app = testScope(
    auth: harness,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    currency: {KKeys.priceCurrency: currency.name},
    child: const App(),
  );
  final repo = ScriptedCatalogRepo(
    FakeCatalogRepo(seed: seed, latency: Duration.zero),
  );
  sl
    ..registerSingleton<CatalogReader>(repo)
    // "إضافة منتج" writes to the same in-memory catalog.
    ..registerSingleton<ProductsWriter>(repo.inner)
    ..registerSingleton<UnitsReader>(repo.inner)
    ..registerSingleton<ProductPhotosRepo>(repo.inner)
    ..registerSingleton<ProductEditor>(editor ?? repo.inner);
  setup?.call(repo);
  await tester.pumpWidget(app);
  await settle(tester);
  appRouter(tester).go(location);
  await settle(tester);
  return repo;
}
