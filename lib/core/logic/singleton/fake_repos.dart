import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/data/models/demo_logins_model.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/scan/repo/fake_ocr_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:get_it/get_it.dart';

/// The fake repos behind every repo interface, for `USE_FAKE_DATA` dev
/// builds. Only `main_dev.dart` imports this file, so no `fake_*` file is
/// in the prod build (tool/prod_import_audit.dart).
void registerFakeRepos(GetIt sl) {
  sl
    ..registerLazySingleton<TokenService>(InMemoryTokenService.new)
    ..registerSingleton<DemoLoginsModel>(DemoAccounts.logins)
    ..registerLazySingleton<AuthRepo>(
      () => FakeAuthRepo(tokens: sl<TokenService>()),
    )
    // The fakes play the server: they check the stored session's
    // permissions, as Laravel would from the token.
    ..registerLazySingleton<CustomersRepo>(
      () => FakeCustomersRepo(permissions: storedPermissions),
    )
    ..registerLazySingleton<CatalogReader>(
      () => FakeCatalogRepo(
        canAddProducts: () =>
            sl<SessionCubit>().state.user?.can(Permission.addProduct) ?? false,
      ),
    )
    // The same in-memory catalog: added products show up at once.
    ..registerLazySingleton<ProductsWriter>(
      () => sl<CatalogReader>() as FakeCatalogRepo,
    )
    ..registerLazySingleton<UnitsReader>(
      () => sl<CatalogReader>() as FakeCatalogRepo,
    )
    ..registerLazySingleton<ProductEditor>(
      () => sl<CatalogReader>() as FakeCatalogRepo,
    )
    ..registerLazySingleton<ProductPhotosRepo>(
      () => sl<CatalogReader>() as FakeCatalogRepo,
    )
    ..registerLazySingleton<ExchangeRateRepo>(FakeExchangeRateRepo.new)
    // Laravel invoices: plays the server for the signed-in user.
    ..registerLazySingleton<SaleDraftRepo>(
      () => FakeSalesRepo(user: () => sl<SessionCubit>().state.user),
    )
    // The same in-memory invoices: a finalized sale counts at once.
    ..registerLazySingleton<DailySalesRepo>(
      () => sl<SaleDraftRepo>() as FakeSalesRepo,
    )
    ..registerLazySingleton<PurchasesRepo>(
      () => FakePurchasesRepo(
        isAdmin: () =>
            sl<SessionCubit>().state.user?.can(Permission.managePurchases) ??
            false,
      ),
    )
    ..registerLazySingleton<RecognitionRepo>(FakeRecognitionRepo.new)
    ..registerLazySingleton<OcrCatalogSource>(() => const FakeOcrCatalog());
}
