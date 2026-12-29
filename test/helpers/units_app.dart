import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog_app.dart';
import 'customers_app.dart' show appRouter, settle, workerToken;
import 'unit_products.dart';

/// The catalog with product 1 sold by the piece, the box and the carton.
final List<ProductModel> unitCatalog = [unitProduct, ...fakeCatalog.skip(1)];

/// Pumps the app over [unitCatalog]: the catalog and the sale know the units.
Future<FakeSalesRepo> pumpUnitsApp(
  WidgetTester tester, {
  String token = workerToken,
  String location = '/products',
  bool dark = false,
  double textScale = 1,
}) async {
  late FakeSalesRepo sales;
  await pumpCatalogApp(
    tester,
    token: token,
    dark: dark,
    textScale: textScale,
    seed: unitCatalog,
    setup: (_) {
      sales = FakeSalesRepo(
        user: () => sl<SessionCubit>().state.user,
        catalog: unitCatalog,
        latency: Duration.zero,
        now: () => DateTime.utc(2026, 12, 9, 10, 15),
      );
      sl
        ..registerSingleton<SaleDraftRepo>(sales)
        ..registerSingleton<InvoiceReader>(sales)
        ..registerSingleton<PurchasesRepo>(
          FakePurchasesRepo(catalog: unitCatalog, latency: Duration.zero),
        )
        ..registerSingleton<ReturnsRepo>(sales);
    },
  );
  if (location != '/products') await goTo(tester, location);
  return sales;
}

Future<void> goTo(WidgetTester tester, String location) async {
  appRouter(tester).go(location);
  await settle(tester);
}

/// A final invoice of 3 pieces and 2 boxes; answers its id.
Future<int> sellUnits(FakeSalesRepo sales) async {
  final id = (await sales.open(const OpenDraftRequest())).dataOrNull!.id;
  for (final (unit, quantity) in [(1, 3), (2, 2)]) {
    await sales.addItem(
      id,
      AddItemRequest.product(1, quantity: quantity, productUnitId: unit),
    );
  }
  await sales.finalize(
    id,
    const FinalizeRequest(
      paymentMode: PaymentMode.full,
      paymentCurrency: MoneyCurrency.usd,
    ),
  );
  return id;
}
