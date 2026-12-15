import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/exchange_rate_model.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'catalog_app.dart' show ScriptedCatalogRepo;
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'scripted_products_repo.dart';
import 'test_app.dart';

/// Demo users of `FakeAuthRepo`: the token decides who is signed in.
const workerId = UserId(1);
const adminId = UserId(2);

/// The rate at 13,000 with switches: [failure] fails every call,
/// [cachedAt] marks the answer as the last rate saved on the device.
final class ScriptedRateRepo implements ExchangeRateRepo {
  ApiError? failure;
  DateTime? cachedAt;
  int sypPerUsd = 13000;
  int calls = 0;

  @override
  Future<ApiResult<ExchangeRateModel>> current() async {
    calls++;
    if (failure case final f?) return Failure(f);
    return Success(
      ExchangeRateModel(
        rate: ExchangeRate(sypPerUsd),
        updatedAt: DateTime.utc(2026, 12, 9, 8),
        cachedAt: cachedAt,
      ),
    );
  }
}

typedef SaleApp = ({
  AuthHarness harness,
  ScriptedRateRepo rate,
  ScriptedProductsRepo products,
  SaleDraftStore drafts,

  /// The fake server: [FakeInvoicesRepo.offline], `serverRate`.
  FakeInvoicesRepo invoices,

  /// The catalog the server sells from (`takeStock`).
  FakeProductsRepo catalog,

  /// The Laravel catalog the scanner looks codes up in.
  ScriptedCatalogRepo lookup,
});

/// Pumps the app signed in with [token] and opens the new sale over the
/// Home tab, like the "+" does. [draft] is saved on the device first (a
/// draft left by an earlier run). [setup] runs before the screen loads.
Future<SaleApp> pumpSaleApp(
  WidgetTester tester, {
  String token = workerToken,
  bool dark = false,
  double textScale = 1,
  SaleDraftModel? draft,
  void Function(SaleApp app)? setup,
}) async {
  tester.usePhoneScreen();
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final harness = AuthHarness(token: token);
  final rate = ScriptedRateRepo();
  final app = testScope(
    auth: harness,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    child: const App(),
  );
  final catalog = sl<ProductsReader>() as FakeProductsRepo;
  final products = ScriptedProductsRepo(catalog);
  final lookup = ScriptedCatalogRepo(FakeCatalogRepo(latency: Duration.zero));
  sl
    ..registerSingleton<CatalogReader>(lookup)
    ..registerSingleton<ExchangeRateRepo>(rate)
    ..registerSingleton<ProductsReader>(products)
    ..registerSingleton<CatalogFiltersRepo>(products);
  final drafts = sl<SaleDraftStore>();
  if (draft != null) {
    await drafts.save(token == workerToken ? workerId : adminId, draft);
  }
  final sale = (
    harness: harness,
    rate: rate,
    products: products,
    drafts: drafts,
    invoices: sl<InvoiceCreator>() as FakeInvoicesRepo,
    catalog: catalog,
    lookup: lookup,
  );
  setup?.call(sale);
  await tester.pumpWidget(app);
  await settle(tester);
  unawaited(appRouter(tester).push<Object?>('/invoices/new'));
  await settle(tester);
  return sale;
}
