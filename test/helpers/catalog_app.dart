import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/recognition/product_code.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_filters_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_query_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/data/models/product_page_model.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'test_app.dart';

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

/// Pumps the app signed in with [token] on the Products tab, over a
/// [ScriptedProductsRepo] and a fake rate ([rateOffline]: no rate at all).
Future<ScriptedProductsRepo> pumpCatalogApp(
  WidgetTester tester, {
  String token = workerToken,
  String location = '/products',
  List<ProductModel>? seed,
  bool dark = false,
  double textScale = 1,
  Currency currency = Currency.syp,
  bool rateOffline = false,
  void Function(ScriptedProductsRepo repo)? setup,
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
  final repo = ScriptedProductsRepo(
    FakeProductsRepo(
      permissions: () async =>
          harness.session.state.user?.permissions ?? const {},
      seed: seed,
      latency: Duration.zero,
    ),
  );
  sl
    ..registerSingleton<ProductsReader>(repo)
    ..registerSingleton<CatalogFiltersRepo>(repo)
    ..registerSingleton<ExchangeRateRepo>(
      FakeExchangeRateRepo(latency: Duration.zero)..offline = rateOffline,
    );
  setup?.call(repo);
  await tester.pumpWidget(app);
  await settle(tester);
  appRouter(tester).go(location);
  await settle(tester);
  return repo;
}
