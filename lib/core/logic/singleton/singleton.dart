import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/constants/server/request_configuration.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/recognition/recognition_pipeline.dart';
import 'package:dental_warehouse/core/logic/interceptors/interceptor.dart';
import 'package:dental_warehouse/core/services/box_text/box_text_cubit.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/core/services/connection/device_connection.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_cubit.dart';
import 'package:dental_warehouse/core/services/photo/image_picker_photo_picker.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/services/printing/device_printer.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/pdf_share_printer.dart';
import 'package:dental_warehouse/core/services/printing/print_job.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/core/services/printing/receipt_renderer.dart';
import 'package:dental_warehouse/core/services/printing/usb/channel_usb_printer_port.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_thermal_printer.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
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
import 'package:dental_warehouse/features/home/providers/daily_sales/daily_sales_cubit.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo_impl.dart';
import 'package:dental_warehouse/features/home/web_services/daily_sales_web_services.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/invoices/providers/customer_account/customer_account_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/debt_payment/debt_payment_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoice_details/invoice_details_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/open_drafts/open_drafts_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/payment_status/payment_status_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/receipt_print/receipt_print_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_return/sale_return_cubit.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo_impl.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/print_job_receipt_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_paper_widget.dart';
import 'package:dental_warehouse/features/invoices/web_services/sales_web_services.dart';
import 'package:dental_warehouse/features/products/providers/barcode_edit/barcode_edit_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_cubit.dart';
import 'package:dental_warehouse/features/products/providers/filter_count/filter_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_photos/product_photos_cubit.dart';
import 'package:dental_warehouse/features/products/providers/recognition_texts/recognition_texts_cubit.dart';
import 'package:dental_warehouse/features/products/providers/stock_count/stock_count_cubit.dart';
import 'package:dental_warehouse/features/products/providers/units_edit/units_edit_cubit.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/catalog_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/product_editor.dart';
import 'package:dental_warehouse/features/products/repo/product_editor_impl.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo.dart';
import 'package:dental_warehouse/features/products/repo/product_photos_repo_impl.dart';
import 'package:dental_warehouse/features/products/repo/products_cache.dart';
import 'package:dental_warehouse/features/products/repo/products_writer.dart';
import 'package:dental_warehouse/features/products/repo/products_writer_impl.dart';
import 'package:dental_warehouse/features/products/repo/units_reader.dart';
import 'package:dental_warehouse/features/products/repo/units_reader_impl.dart';
import 'package:dental_warehouse/features/products/web_services/catalog_web_services.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_details/purchase_details_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_form/purchase_form_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchase_product_search/purchase_product_search_cubit.dart';
import 'package:dental_warehouse/features/purchases/providers/purchases_list/purchases_list_cubit.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo_impl.dart';
import 'package:dental_warehouse/features/purchases/web_services/purchases_web_services.dart';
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
import 'package:dental_warehouse/features/settings/providers/printer_settings/printer_settings_cubit.dart';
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
/// app-wide cubits (ThemeCubit, SessionCubit, SaleDraftCubit) are lazy
/// singletons; screen cubits (LoginCubit) are factories.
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
    ..registerLazySingleton<ConnectionService>(DeviceConnection.new)
    ..registerLazySingleton<ConnectivityCheck>(
      () => isOnline ?? _connectivityPlusCheck,
    )
    ..registerLazySingleton<Dio>(
      () => RequestConfiguration.createDio(
        config: config,
        tokens: sl<TokenService>(),
        log: kDebugMode ? debugPrint : null,
        onSessionEnded: sl<SessionExpiry>().notify,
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
  _registerPurchases(real: real);
  _registerHome(real: real);
  _registerPrinting();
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
    ..registerLazySingleton<CatalogWebServices>(
      () => CatalogWebServices(sl<Dio>()),
    )
    ..registerLazySingleton<ExchangeRateWebServices>(
      () => ExchangeRateWebServices(sl<Dio>()),
    );
  if (real) {
    sl
      // The Laravel catalog (ADR-0005); screens move to it in PR 35.
      ..registerLazySingleton<CatalogReader>(
        () => CatalogRepoImpl(
          sl<CatalogWebServices>(),
          ProductsCache(sl<CachingServices>()),
          log: kDebugMode ? debugPrint : null,
        ),
      )
      ..registerLazySingleton<ProductsWriter>(
        () => ProductsWriterImpl(
          sl<CatalogWebServices>(),
          ProductsCache(sl<CachingServices>()),
        ),
      )
      ..registerLazySingleton<ProductEditor>(
        () => ProductEditorImpl(
          sl<CatalogWebServices>(),
          ProductsCache(sl<CachingServices>()),
        ),
      )
      ..registerLazySingleton<UnitsReader>(
        () => UnitsReaderImpl(sl<CatalogWebServices>()),
      )
      ..registerLazySingleton<ProductPhotosRepo>(
        () => ProductPhotosRepoImpl(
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
    ..registerLazySingleton<CurrencyCubit>(
      () => CurrencyCubit(sl<CachingServices>()),
    )
    ..registerLazySingleton<ExchangeRateCubit>(
      () => ExchangeRateCubit(sl<ExchangeRateRepo>()),
    );
  registerCatalogCubits(sl);
}

void _registerInvoices({required bool real}) {
  sl.registerLazySingleton<SalesWebServices>(() => SalesWebServices(sl<Dio>()));
  if (real) {
    sl.registerLazySingleton<SaleDraftRepo>(
      () => SalesRepoImpl(
        sl<SalesWebServices>(),
        cachedProducts: () =>
            ProductsCache(sl<CachingServices>()).cachedProducts()?.products ??
            const [],
      ),
    );
  }
  // One Laravel invoices instance serves its four interfaces.
  sl
    ..registerLazySingleton<InvoiceReader>(
      () => sl<SaleDraftRepo>() as InvoiceReader,
    )
    ..registerLazySingleton<ReturnsRepo>(
      () => sl<SaleDraftRepo>() as ReturnsRepo,
    )
    ..registerLazySingleton<DebtsRepo>(() => sl<SaleDraftRepo>() as DebtsRepo);
  sl.registerLazySingleton<SaleDraftIdStore>(
    () => SaleDraftIdStore(sl<CachingServices>()),
  );
  sl.registerLazySingleton<SaleDraftCubit>(() => buildSaleDraftCubit(sl));
  registerInvoiceCubits(sl);
}

/// The one open sale, following the signed-in seller. Shared with
/// `test/helpers/test_app.dart`.
SaleDraftCubit buildSaleDraftCubit(GetIt sl) => SaleDraftCubit(
  sl<SaleDraftRepo>(),
  sl<SaleDraftIdStore>(),
  userId: sl<SessionCubit>().state.user?.id.value,
  sellers: sl<SessionCubit>().stream.map((s) => s.user?.id.value),
  catalog: sl<CatalogReader>(),
);

void _registerPurchases({required bool real}) {
  sl.registerLazySingleton<PurchasesWebServices>(
    () => PurchasesWebServices(sl<Dio>()),
  );
  if (real) {
    sl.registerLazySingleton<PurchasesRepo>(
      () => PurchasesRepoImpl(sl<PurchasesWebServices>()),
    );
  }
  registerPurchasesCubits(sl);
}

/// Screen cubits of the purchases (factories). Public so widget tests
/// register exactly what the app does, over test repos.
void registerPurchasesCubits(GetIt sl) {
  sl
    ..registerFactory<PurchasesListCubit>(
      () => PurchasesListCubit(sl<PurchasesRepo>()),
    )
    ..registerFactoryParam<PurchaseDetailsCubit, int, void>(
      (id, _) => PurchaseDetailsCubit(sl<PurchasesRepo>(), id),
    )
    ..registerFactoryParam<PurchaseFormCubit, Currency, void>(
      (currency, _) =>
          PurchaseFormCubit(sl<PurchasesRepo>(), startCurrency: currency),
    )
    ..registerFactory<PurchaseProductSearchCubit>(
      () => PurchaseProductSearchCubit(sl<CatalogReader>()),
    );
}

void _registerHome({required bool real}) {
  sl.registerLazySingleton<DailySalesWebServices>(
    () => DailySalesWebServices(sl<Dio>()),
  );
  if (real) {
    sl.registerLazySingleton<DailySalesRepo>(
      () => DailySalesRepoImpl(sl<DailySalesWebServices>()),
    );
  }
  registerHomeCubits(sl);
}

/// Screen cubits of home. Public so widget tests register exactly what the
/// app does, over test repos.
void registerHomeCubits(GetIt sl) => sl.registerFactory<DailySalesCubit>(
  () => DailySalesCubit(sl<DailySalesRepo>()),
);

/// The real printer also in fake-data builds: that is how a printer is
/// tried out without a server.
void _registerPrinting() {
  sl
    ..registerLazySingleton<UsbPrinterPort>(() => const ChannelUsbPrinterPort())
    ..registerLazySingleton<ReceiptRenderer>(
      () => WidgetReceiptRenderer(
        receiptOf: (job) => ReceiptPaperWidget(
          framed: false,
          child: PrintJobReceiptWidget(job: job),
        ),
      ),
    )
    ..registerLazySingleton<PrinterSettingsStore>(
      () => PrinterSettingsStore(sl<CachingServices>()),
    )
    ..registerLazySingleton<InvoicePrinter>(
      () => DevicePrinter(sl<PrinterSettingsStore>(), (settings) {
        final usb = settings.usb;
        if (usb == null) return null;
        return UsbThermalPrinter(
          port: sl<UsbPrinterPort>(),
          printer: usb,
          renderer: sl<ReceiptRenderer>(),
          paper: settings.paper,
          openDrawer: settings.openDrawer,
        );
      }),
    )
    ..registerLazySingleton<InvoicePrinter>(
      () => PdfSharePrinter(
        renderer: sl<ReceiptRenderer>(),
        paper: () => sl<PrinterSettingsStore>().read().paper,
      ),
      instanceName: PdfSharePrinter.instanceName,
    );
  registerPrintingCubits(sl);
}

/// The printer settings screen. Public so widget tests register exactly
/// what the app does, over a fake USB port.
void registerPrintingCubits(GetIt sl) =>
    sl.registerFactory<PrinterSettingsCubit>(
      () => PrinterSettingsCubit(
        sl<PrinterSettingsStore>(),
        sl<UsbPrinterPort>(),
        sl<InvoicePrinter>(),
      ),
    );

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
    // Product photo (add product): camera or library via image_picker.
    ..registerLazySingleton<PhotoPicker>(ImagePickerPhotoPicker.new)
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
      (request, _) =>
          BarcodeScanCubit(sl<CatalogReader>(), sl<SaleDraftCubit>(), request),
    );
}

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
    ..registerFactoryParam<ReceiptPrintCubit, PrintJob, int>(
      (job, copies) => ReceiptPrintCubit(
        sl<PrinterSettingsStore>(),
        sl<InvoicePrinter>(),
        sl<InvoicePrinter>(instanceName: PdfSharePrinter.instanceName),
        job,
        copies: copies,
      ),
    )
    ..registerFactory<InvoicesListCubit>(
      () => InvoicesListCubit(sl<InvoiceReader>(), clock: clock),
    )
    // The param is the signed-in seller's id.
    ..registerFactoryParam<OpenDraftsCubit, int, void>(
      (sellerId, _) => OpenDraftsCubit(
        sl<InvoiceReader>(),
        sl<SaleDraftCubit>(),
        sellerId: sellerId,
      ),
    )
    // The param is the invoice id.
    ..registerFactoryParam<InvoiceDetailsCubit, int, void>(
      (id, _) =>
          InvoiceDetailsCubit(sl<InvoiceReader>(), sl<ReturnsRepo>(), id),
    )
    // The params are the invoice id and the default refund currency.
    ..registerFactoryParam<SaleReturnCubit, int, MoneyCurrency>(
      (id, currency) => SaleReturnCubit(
        sl<InvoiceReader>(),
        sl<ReturnsRepo>(),
        id,
        refundCurrency: currency,
      ),
    )
    // The params are the invoice id and the payment currency to start with.
    ..registerFactoryParam<DebtPaymentCubit, int, MoneyCurrency>(
      (id, currency) => DebtPaymentCubit(
        sl<InvoiceReader>(),
        sl<DebtsRepo>(),
        id,
        startCurrency: currency,
      ),
    )
    // The params are the invoice id and the currency to start with.
    ..registerFactoryParam<PaymentStatusCubit, int, MoneyCurrency>(
      (id, currency) => PaymentStatusCubit(
        sl<InvoiceReader>(),
        sl<DebtsRepo>(),
        id,
        startCurrency: currency,
      ),
    )
    // The param is the customer id.
    ..registerFactoryParam<CustomerAccountCubit, CustomerId, void>(
      (customer, _) => CustomerAccountCubit(sl<DebtsRepo>(), customer),
    )
    ..registerFactory<SaleProductSearchCubit>(
      () => SaleProductSearchCubit(sl<CatalogReader>()),
    )
    // The param is the payment currency to start with.
    ..registerFactoryParam<SaleCheckoutCubit, MoneyCurrency, void>(
      (currency, _) =>
          SaleCheckoutCubit(sl<SaleDraftRepo>(), currency: currency),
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
    ..registerFactory<CatalogCartCubit>(
      () => CatalogCartCubit(sl<SaleDraftCubit>(), sl<ConnectionService>()),
    )
    ..registerFactory<CatalogFiltersCubit>(
      () => CatalogFiltersCubit(sl<CatalogReader>()),
    )
    ..registerFactory<FilterCountCubit>(
      () => FilterCountCubit(sl<CatalogReader>()),
    )
    ..registerFactoryParam<ProductDetailsCubit, int, void>(
      (id, _) =>
          ProductDetailsCubit(sl<CatalogReader>(), sl<ConnectionService>(), id),
    )
    ..registerFactoryParam<BarcodeEditCubit, ProductModel, ProductUnitModel?>(
      (product, unit) => BarcodeEditCubit(
        sl<ProductsWriter>(),
        sl<ProductEditor>(),
        product,
        unit: unit,
      ),
    )
    ..registerFactoryParam<UnitsEditCubit, int, void>(
      (id, _) => UnitsEditCubit(
        sl<ProductEditor>(),
        sl<UnitsReader>(),
        sl<ProductsWriter>(),
        id,
      ),
    )
    ..registerFactoryParam<RecognitionTextsCubit, ProductModel, void>(
      (product, _) => RecognitionTextsCubit(sl<ProductEditor>(), product),
    )
    ..registerFactoryParam<BoxTextCubit, int, List<String>>(
      (productId, lines) => BoxTextCubit(sl<ProductEditor>(), productId, lines),
    )
    ..registerFactoryParam<StockCountCubit, ProductModel, void>(
      (product, _) => StockCountCubit(sl<ProductEditor>(), product),
    )
    ..registerFactoryParam<ProductPhotosCubit, int, void>(
      (id, _) => ProductPhotosCubit(
        sl<CatalogReader>(),
        sl<ProductPhotosRepo>(),
        sl<PhotoPicker>(),
        id,
      ),
    )
    ..registerFactoryParam<ProductFormCubit, Currency, void>(
      (currency, _) => ProductFormCubit(
        sl<CatalogReader>(),
        sl<ProductsWriter>(),
        sl<PhotoPicker>(),
        sl<UnitsReader>(),
        startCurrency: currency,
      ),
    );
}
