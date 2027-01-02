import 'dart:async';

import 'package:dental_warehouse/core/app.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_harness.dart';
import 'catalog_app.dart' show ScriptedCatalogRepo;
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'pump_component.dart';
import 'test_app.dart';

/// Demo users of `FakeAuthRepo`: the token decides who is signed in.
const workerId = UserId(1);
const adminId = UserId(2);

/// A product of the Laravel fake catalog by id.
ProductModel catalogProduct(int id) =>
    fakeCatalog.firstWhere((p) => p.id == id);

typedef SaleApp = ({
  AuthHarness harness,

  /// The fake Laravel server: `offline`, stock, finalized invoices.
  FakeSalesRepo sales,

  /// The draft id kept on the device.
  SaleDraftIdStore drafts,

  /// The Laravel catalog the search and the scanner read.
  ScriptedCatalogRepo lookup,
});

/// Products of the main categories the fake catalog does not have, for
/// the price-name review: labs (طبيب / عموم) and a main category with no
/// key ("سعر 1" / "سعر 2").
final List<ProductModel> priceNameProducts = List.unmodifiable([
  ProductModel(
    id: 901,
    name: 'جبس أسنان صلب (1 كغ)',
    productCode: 'LAB-901',
    category: const CategoryModel(
      id: 301,
      name: 'مواد مخبرية',
      parent: CategoryModel(id: 300, key: 'labs', name: 'مخابر'),
    ),
    prices: ProductPricesModel(first: fakePair(900), second: fakePair(1100)),
    stockQuantity: 30,
  ),
  ProductModel(
    id: 902,
    name: 'قفازات فحص (100 قطعة)',
    productCode: 'NEW-902',
    category: const CategoryModel(
      id: 401,
      name: 'مستهلكات',
      parent: CategoryModel(id: 400, name: 'تصنيف جديد'),
    ),
    prices: ProductPricesModel(first: fakePair(500), second: fakePair(600)),
    stockQuantity: 50,
  ),
]);

/// Pumps the app signed in with [token] and opens the new sale over the
/// Home tab, like the "+" does. [setup] runs before the screen loads (to
/// keep a draft id on the device, or to take the server offline);
/// [signedIn] once the seller is in, before the sale opens.
/// [cachedIds]: the products the device has cached for the type-ahead
/// (null: all of them, a device that has opened the catalog).
Future<SaleApp> pumpSaleApp(
  WidgetTester tester, {
  String token = workerToken,
  bool dark = false,
  double textScale = 1,
  FutureOr<void> Function(SaleApp app)? setup,
  Future<void> Function(SaleApp app)? signedIn,
  List<ProductModel> extraProducts = const [],
  Set<int>? cachedIds,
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
    child: const App(),
  );
  if (extraProducts.isNotEmpty) {
    // The fake server over the catalog plus [extraProducts].
    final customers = sl<CustomersRepo>() as FakeCustomersRepo;
    final sales = FakeSalesRepo(
      user: () => harness.session.state.user,
      customer: customers.peek,
      catalog: [...fakeCatalog, ...extraProducts],
      latency: Duration.zero,
      now: () => DateTime.utc(2026, 12, 9, 10, 15),
    );
    await sl.unregister<SaleDraftRepo>();
    await sl.unregister<InvoiceReader>();
    await sl.unregister<ReturnsRepo>();
    await sl.unregister<DebtsRepo>();
    sl
      ..registerSingleton<SaleDraftRepo>(sales)
      ..registerSingleton<InvoiceReader>(sales)
      ..registerSingleton<ReturnsRepo>(sales)
      ..registerSingleton<DebtsRepo>(sales);
  }
  final lookup = ScriptedCatalogRepo(
    FakeCatalogRepo(
      seed: [...fakeCatalog, ...extraProducts],
      latency: Duration.zero,
      cachedIds: cachedIds,
    ),
  );
  sl
    ..registerSingleton<CatalogReader>(lookup)
    ..registerSingleton<ProductEditor>(lookup.inner);
  final sale = (
    harness: harness,
    sales: sl<SaleDraftRepo>() as FakeSalesRepo,
    drafts: sl<SaleDraftIdStore>(),
    lookup: lookup,
  );
  await setup?.call(sale);
  await tester.pumpWidget(app);
  await settle(tester);
  await signedIn?.call(sale);
  unawaited(appRouter(tester).push<Object?>('/invoices/new'));
  await settle(tester);
  return sale;
}

/// The sale screen's cubit.
SaleDraftCubit saleCubit(WidgetTester tester) => tester
    .element(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SaleView'),
    )
    .read<SaleDraftCubit>();

/// Builds the draft through the server, as the seller would: [items] are
/// (product id, quantity), then the customer by id.
Future<void> seedSale(
  WidgetTester tester, {
  List<(int, int)> items = const [(1, 2), (2, 1)],
  int? customer,
}) async {
  final cubit = saleCubit(tester);
  for (final (id, quantity) in items) {
    await cubit.addProduct(id, quantity: quantity);
  }
  if (customer != null) {
    await cubit.setCustomer(
      fakeCustomers.firstWhere((c) => c.id == CustomerId(customer)),
    );
  }
  await settle(tester);
}
