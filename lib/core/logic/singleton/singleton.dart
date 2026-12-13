import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_pipeline.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_cubit.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo_impl.dart';
import 'package:dental_warehouse/features/auth/web_services/auth_web_services.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_form/customer_form_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_cubit.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo_impl.dart';
import 'package:dental_warehouse/features/customers/web_services/customers_web_services.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo_impl.dart';
import 'package:dental_warehouse/features/exchange_rate/web_services/exchange_rate_web_services.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_audit/invoice_audit_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_correction/payment_correction_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/invoices_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_store.dart';
// The Laravel invoices (ADR-0005). Prefixed until PR 40 removes the old
// InvoiceReader of the same name.
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart'
    as sales;
import 'package:dental_warehouse/features/invoices/repo/sales_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/web_services/invoices_web_services.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/repo/catalog_cache.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_repo.dart';
import 'package:dental_warehouse/features/products/repo/products_repo_impl.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:dental_warehouse/features/products/web_services/products_web_services.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:dental_warehouse/features/scan/providers/barcode_scan/barcode_scan_cubit.dart';
import 'package:dental_warehouse/features/scan/providers/camera_permission/camera_permission_cubit.dart';
import 'package:dental_warehouse/features/scan/providers/photo_recognition/photo_recognition_cubit.dart';
import 'package:dental_warehouse/features/scan/repo/barcode_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/image_similarity_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_recognizer.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo_impl.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:dental_warehouse/features/scan/web_services/scan_web_services.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

/// The app's service locator. Read it only from UI and bootstrap code, via
/// `statics.dart`; repos, cubits and business logic get their dependencies
/// through constructors (CLAUDE.md v2 section 4).
final GetIt sl = GetIt.instance;

/// Registers everything once, before `runApp`.
///
/// [cacheDirectory] is the documents folder from `path_provider` in the app
/// and a temp folder in tests. [isOnline] defaults to `connectivity_plus`.
///
/// Lifetimes: config and cache are singletons; web services, repos and
/// app-wide cubits (ThemeCubit, SessionCubit) are lazy singletons; screen
/// cubits (LoginCubit) are factories.
///
/// `USE_FAKE_DATA` swaps the repos for fakes through [registerFakeRepos].
/// Only `main_dev.dart` passes it, so the prod build never imports a
/// `fake_*` file (CLAUDE.md section 3; tool/prod_import_audit.dart).
Future<void> setupDI({
  required AppConfig config,
  required String cacheDirectory,
  ConnectivityCheck? isOnline,
  FakeRepoRegistrar? registerFakeRepos,
}) async {
  if (config.useFakeData && registerFakeRepos == null) {
    throw StateError('USE_FAKE_DATA is for dev builds only (main_dev.dart).');
  }
  final real = !config.useFakeData;
  final cache = await CachingServices.open(
    directory: cacheDirectory,
    boxName: KKeys.cacheBox,
  );
  sl
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<CachingServices>(cache)
    ..registerLazySingleton<SessionExpiry>(
      SessionExpiry.new,
      dispose: (expiry) => expiry.dispose(),
    )
    ..registerLazySingleton<ConnectivityCheck>(
      () => isOnline ?? _connectivityPlusCheck,
    )
    ..registerLazySingleton<Dio>(
      () => RequestConfiguration.createDio(
        config: config,
        tokens: sl<TokenService>(),
        log: kDebugMode ? debugPrint : null,
        onUnauthorized: sl<SessionExpiry>().notify,
        isOnline: sl<ConnectivityCheck>(),
      ),
      dispose: (dio) => dio.close(),
    )
    ..registerLazySingleton<ThemeCubit>(
      () => ThemeCubit(sl<CachingServices>()),
      dispose: (cubit) => cubit.close(),
    );
  if (real) {
    sl.registerLazySingleton<TokenService>(SecureTokenService.new);
  }
  _registerAuth(real: real);
  _registerCustomers(real: real);
  _registerCatalog(real: real);
  _registerInvoices(real: real);
  _registerScan(real: real);
  if (!real) registerFakeRepos!(sl);
}

/// Registers the fake repo behind every repo interface (and an in-memory
/// token store). Implemented in `fake_repos.dart`, which only
/// `main_dev.dart` imports.
typedef FakeRepoRegistrar = void Function(GetIt sl);

void _registerAuth({required bool real}) {
  sl.registerLazySingleton<AuthWebServices>(() => AuthWebServices(sl<Dio>()));
  if (real) {
    sl.registerLazySingleton<AuthRepo>(
      () => AuthRepoImpl(sl<AuthWebServices>(), sl<TokenService>()),
    );
  }
  sl
    ..registerLazySingleton<SessionCubit>(
      () => SessionCubit(sl<AuthRepo>(), sl<SessionExpiry>()),
      dispose: (cubit) => cubit.close(),
    )
    ..registerFactory<LoginCubit>(
      () => LoginCubit(sl<AuthRepo>(), sl<SessionCubit>()),
    );
}

/// The signed-in user's permissions, as the server would know them from
/// the token. Fake repos answer with it.
Future<Set<Permission>> storedPermissions() async =>
    (await sl<AuthRepo>().currentUser()).dataOrNull?.permissions ?? const {};

void _registerCatalog({required bool real}) {
  sl
    ..registerLazySingleton<ProductsWebServices>(
      () => ProductsWebServices(sl<Dio>()),
    )
    ..registerLazySingleton<CatalogWebServices>(
      () => CatalogWebServices(sl<Dio>()),
    )
    ..registerLazySingleton<ExchangeRateWebServices>(
      () => ExchangeRateWebServices(sl<Dio>()),
    );
  if (real) {
    sl
      // One instance serves every products interface.
      ..registerLazySingleton<ProductsReader>(
        () => ProductsRepoImpl(
          sl<ProductsWebServices>(),
          CatalogCache(sl<CachingServices>()),
        ),
      )
      // The Laravel catalog (ADR-0005); screens move to it in PR 35.
      ..registerLazySingleton<CatalogReader>(
        () => CatalogRepoImpl(
          sl<CatalogWebServices>(),
          ProductsCache(sl<CachingServices>()),
        ),
      )
      ..registerLazySingleton<ExchangeRateRepo>(
        () => ExchangeRateRepoImpl(
          sl<ExchangeRateWebServices>(),
          sl<CachingServices>(),
        ),
      );
  }
  sl
    ..registerLazySingleton<CatalogFiltersRepo>(
      () => sl<ProductsReader>() as CatalogFiltersRepo,
    )
    ..registerLazySingleton<CurrencyCubit>(
      () => CurrencyCubit(sl<CachingServices>()),
    )
    ..registerLazySingleton<ExchangeRateCubit>(
      () => ExchangeRateCubit(sl<ExchangeRateRepo>()),
    );
  registerCatalogCubits(sl);
}

void _registerInvoices({required bool real}) {
  sl.registerLazySingleton<InvoicesWebServices>(
    () => InvoicesWebServices(sl<Dio>()),
  );
  sl.registerLazySingleton<SalesWebServices>(() => SalesWebServices(sl<Dio>()));
  if (real) {
    // One instance serves every invoices interface.
    sl
      ..registerLazySingleton<InvoiceCreator>(
        () => InvoicesRepoImpl(sl<InvoicesWebServices>()),
      )
      ..registerLazySingleton<sales.SaleDraftRepo>(
        () => SalesRepoImpl(sl<SalesWebServices>()),
      );
  }
  // One Laravel invoices instance serves its four interfaces too.
  sl
    ..registerLazySingleton<sales.InvoiceReader>(
      () => sl<sales.SaleDraftRepo>() as sales.InvoiceReader,
    )
    ..registerLazySingleton<sales.ReturnsRepo>(
      () => sl<sales.SaleDraftRepo>() as sales.ReturnsRepo,
    )
    ..registerLazySingleton<sales.DebtsRepo>(
      () => sl<sales.SaleDraftRepo>() as sales.DebtsRepo,
    );
  sl
    ..registerLazySingleton<CustomerCreditRepo>(
      () => sl<InvoiceCreator>() as CustomerCreditRepo,
    )
    ..registerLazySingleton<InvoiceReader>(
      () => sl<InvoiceCreator>() as InvoiceReader,
    )
    ..registerLazySingleton<ReturnCreator>(
      () => sl<InvoiceCreator>() as ReturnCreator,
    )
    ..registerLazySingleton<PaymentCorrector>(
      () => sl<InvoiceCreator>() as PaymentCorrector,
    )
    ..registerLazySingleton<InvoiceAuditReader>(
      () => sl<InvoiceCreator>() as InvoiceAuditReader,
    )
    ..registerLazySingleton<SaleDraftStore>(
      () => SaleDraftStore(sl<CachingServices>()),
    );
  registerInvoiceCubits(sl);
}

void _registerScan({required bool real}) {
  sl.registerLazySingleton<ScanWebServices>(() => ScanWebServices(sl<Dio>()));
  if (real) {
    sl
      ..registerLazySingleton<RecognitionRepo>(
        () => RecognitionRepoImpl(sl<ScanWebServices>()),
      )
      ..registerLazySingleton<OcrCatalogSource>(
        () => CachedOcrCatalog(ProductsCache(sl<CachingServices>())),
      );
  }
  sl
    ..registerLazySingleton<CameraPermissionService>(
      () => const DeviceCameraPermission(),
    )
    ..registerLazySingleton<ScannerViewFactory>(
      () => const MobileScannerViewFactory(),
    )
    // Photo recognition: device camera, ML Kit text, image resizing.
    ..registerLazySingleton<PhotoCameraViewFactory>(
      () => const DevicePhotoCameraViewFactory(),
    )
    ..registerLazySingleton<PhotoTextReader>(
      MlKitTextReader.new,
      dispose: (reader) => (reader as MlKitTextReader).close(),
    )
    ..registerLazySingleton<PhotoBarcodeReader>(
      MobileScannerPhotoReader.new,
      dispose: (reader) => (reader as MobileScannerPhotoReader).close(),
    )
    ..registerLazySingleton<PhotoFiles>(() => const DevicePhotoFiles());
  registerScanCubits(sl);
}

/// Scan cubits and the recognition pipeline. The test harness calls
/// this too, over its fakes.
void registerScanCubits(GetIt sl) {
  sl
    ..registerFactory<RecognitionPipeline>(
      () => RecognitionPipeline([
        BarcodeRecognizer(sl<PhotoBarcodeReader>(), sl<CatalogReader>()),
        OcrRecognizer(sl<OcrCatalogSource>()),
        ImageSimilarityRecognizer(sl<RecognitionRepo>(), sl<PhotoFiles>()),
      ]),
    )
    ..registerFactory<PhotoRecognitionCubit>(
      () => PhotoRecognitionCubit(
        sl<RecognitionPipeline>(),
        sl<PhotoTextReader>(),
        sl<CatalogReader>(),
        sl<PhotoFiles>(),
      ),
    )
    ..registerFactory<CameraPermissionCubit>(
      () => CameraPermissionCubit(sl<CameraPermissionService>()),
    )
    ..registerFactoryParam<BarcodeScanCubit, ScanRequestModel, void>(
      (request, _) => BarcodeScanCubit(sl<CatalogReader>(), request),
    );
}

/// Arguments of [SaleDraftCubit]: the signed-in seller.
typedef SaleDraftArgs = ({UserId user, Set<Permission> permissions});

/// Screen cubits of the sale flow and the invoices pages (factories).
/// Public so widget tests register exactly what the app does, over test
/// repos.
///
/// [clock] decides "today" for the invoices list (tests fix it).
void registerInvoiceCubits(
  GetIt sl, {
  DateTime Function() clock = DateTime.now,
}) {
  sl
    ..registerFactory<InvoicesListCubit>(
      () => InvoicesListCubit(sl<InvoiceReader>(), clock: clock),
    )
    ..registerFactoryParam<InvoiceDetailsCubit, SaleInvoiceId, void>(
      (id, _) => InvoiceDetailsCubit(sl<InvoiceReader>(), id),
    )
    ..registerFactoryParam<SaleReturnCubit, SaleInvoiceId, void>(
      (id, _) => SaleReturnCubit(sl<InvoiceReader>(), sl<ReturnCreator>(), id),
    )
    ..registerFactoryParam<PaymentCorrectionCubit, SaleInvoiceId, void>(
      (id, _) => PaymentCorrectionCubit(
        sl<InvoiceReader>(),
        sl<PaymentCorrector>(),
        id,
      ),
    )
    ..registerFactoryParam<InvoiceAuditCubit, SaleInvoiceId, void>(
      (id, _) => InvoiceAuditCubit(sl<InvoiceAuditReader>(), id),
    )
    ..registerFactoryParam<SaleDraftCubit, SaleDraftArgs, void>(
      (args, _) => SaleDraftCubit(
        sl<SaleDraftStore>(),
        sl<ExchangeRateRepo>(),
        user: args.user,
        permissions: args.permissions,
        products: sl<ProductsReader>(),
      ),
    )
    ..registerFactory<SaleProductSearchCubit>(
      () => SaleProductSearchCubit(sl<ProductsReader>()),
    )
    ..registerFactory<SaleCheckoutCubit>(
      () => SaleCheckoutCubit(sl<InvoiceCreator>(), sl<CustomerCreditRepo>()),
    )
    ..registerFactory<SaleCustomerPickerCubit>(
      () => SaleCustomerPickerCubit(sl<CustomersRepo>()),
    );
}

void _registerCustomers({required bool real}) {
  sl.registerLazySingleton<CustomersWebServices>(
    () => CustomersWebServices(sl<Dio>()),
  );
  if (real) {
    // One instance serves both interfaces.
    sl.registerLazySingleton<CustomersRepo>(
      () => CustomersRepoImpl(sl<CustomersWebServices>()),
    );
  }
  sl.registerLazySingleton<CustomerAdminRepo>(
    () => sl<CustomersRepo>() as CustomerAdminRepo,
  );
  registerCustomerCubits(sl);
}

/// Arguments of [CustomerFormCubit]: a null `id` means "add".
typedef CustomerFormArgs = ({CustomerId? id});

/// Screen cubits of the customers feature (factories). Public so widget
/// tests register exactly what the app does, over a test repo.
void registerCustomerCubits(GetIt sl) {
  sl
    ..registerFactory<CustomersListCubit>(
      () => CustomersListCubit(sl<CustomersRepo>()),
    )
    ..registerFactoryParam<CustomerDetailsCubit, CustomerId, void>(
      (id, _) => CustomerDetailsCubit(
        sl<CustomersRepo>(),
        sl<CustomerAdminRepo>(),
        id,
      ),
    )
    ..registerFactoryParam<CustomerFormCubit, CustomerFormArgs, void>(
      (args, _) => CustomerFormCubit(sl<CustomersRepo>(), id: args.id),
    );
}

Future<bool> _connectivityPlusCheck() async {
  final results = await Connectivity().checkConnectivity();
  return results.any((r) => r != ConnectivityResult.none);
}

/// Screen cubits of the catalog (factories). Public so widget tests
/// register exactly what the app does, over test repos.
void registerCatalogCubits(GetIt sl) {
  sl
    ..registerFactory<CatalogCubit>(() => CatalogCubit(sl<CatalogReader>()))
    ..registerFactory<CatalogFiltersCubit>(
      () => CatalogFiltersCubit(sl<CatalogReader>()),
    )
    ..registerFactory<FilterCountCubit>(
      () => FilterCountCubit(sl<CatalogReader>()),
    )
    ..registerFactoryParam<ProductDetailsCubit, int, void>(
      (id, _) => ProductDetailsCubit(sl<CatalogReader>(), id),
    );
}
