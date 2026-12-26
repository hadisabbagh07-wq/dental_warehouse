import 'dart:async';

import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/camera_permission/camera_permission_service.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';
import 'package:dental_warehouse/core/services/photo/photo_picker.dart';
import 'package:dental_warehouse/core/services/printing/invoice_printer.dart';
import 'package:dental_warehouse/core/services/printing/pdf_share_printer.dart';
import 'package:dental_warehouse/core/services/printing/printer_settings.dart';
import 'package:dental_warehouse/core/services/printing/usb/usb_printer_port.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/services/session_expiry.dart';
import 'package:dental_warehouse/core/services/token_service.dart';
import 'package:dental_warehouse/features/auth/providers/login/login_cubit.dart';
import 'package:dental_warehouse/features/auth/repo/auth_repo.dart';
import 'package:dental_warehouse/features/auth/repo/fake_auth_repo.dart';
import 'package:dental_warehouse/features/customers/repo/customers_repo.dart';
import 'package:dental_warehouse/features/customers/repo/fake_customers_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/exchange_rate_repo.dart';
import 'package:dental_warehouse/features/exchange_rate/repo/fake_exchange_rate_repo.dart';
import 'package:dental_warehouse/features/home/repo/daily_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:dental_warehouse/features/invoices/repo/sale_draft_id_store.dart';
import 'package:dental_warehouse/features/invoices/repo/sales_repo.dart';
import 'package:dental_warehouse/features/products/repo/catalog_reader.dart';
import 'package:dental_warehouse/features/products/repo/fake_catalog_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/fake_purchases_repo.dart';
import 'package:dental_warehouse/features/purchases/repo/purchases_repo.dart';
import 'package:dental_warehouse/features/scan/repo/fake_ocr_catalog.dart';
import 'package:dental_warehouse/features/scan/repo/fake_recognition_repo.dart';
import 'package:dental_warehouse/features/scan/repo/ocr_catalog_source.dart';
import 'package:dental_warehouse/features/scan/repo/photo_barcode_reader.dart';
import 'package:dental_warehouse/features/scan/repo/photo_files.dart';
import 'package:dental_warehouse/features/scan/repo/photo_text_reader.dart';
import 'package:dental_warehouse/features/scan/repo/recognition_repo.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/photo_camera_widget.dart';
import 'package:dental_warehouse/features/scan/ui/widgets/scanner_view_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_caching_services.dart';
import 'fake_connection.dart';
import 'photo_fakes.dart';
import 'print_fakes.dart';
import 'scan_fakes.dart';
import 'test_app.dart';

/// A fake auth backend (no latency) wired like `setupDI()` does it: config,
/// token service, session expiry, [AuthRepo], the app-wide [SessionCubit]
/// and the [LoginCubit] factory, registered in get_it. `testScope(auth:)`
/// calls [install]; get_it is reset when the test ends.
final class AuthHarness {
  new({String? token})
    : tokens = InMemoryTokenService(token),
      expiry = SessionExpiry(),
      _repoOverride = null {
    repo = FakeAuthRepo(tokens: tokens, latency: Duration.zero);
  }

  new _(this.tokens, this.expiry, this._repoOverride, FakeAuthRepo fake) {
    repo = fake;
  }

  final InMemoryTokenService tokens;
  final SessionExpiry expiry;
  final AuthRepo? _repoOverride;

  /// The default fake; tests flip `repo.offline`.
  late final FakeAuthRepo repo;

  /// Where sale drafts are kept (in memory); seed it to test a restore.
  final FakeCachingServices draftCache = FakeCachingServices();

  /// The device's network; tests flip it with `connection.set(...)`.
  final FakeConnection connection = FakeConnection();

  /// The camera permission (granted unless a test says otherwise).
  final FakeCameraPermission camera = FakeCameraPermission();

  /// The still camera: `scanner.read(code)` plays a barcode.
  final FakeScannerViewFactory scanner = FakeScannerViewFactory();

  /// Photo recognition without a device: the still photo camera, the
  /// text and barcodes "read" on it, and its files.
  final FakePhotoCameraViewFactory photoCamera = FakePhotoCameraViewFactory();
  final FakePhotoTextReader photoText = FakePhotoTextReader();
  final FakePhotoBarcodeReader photoCodes = FakePhotoBarcodeReader();
  final FakePhotoFiles photoFiles = FakePhotoFiles();

  /// The product photo (add product): answers a sample photo.
  final FakePhotoPicker photos = FakePhotoPicker();

  /// The USB port and the printer; tests plug printers in and script
  /// results.
  final FakeUsbPort usb = FakeUsbPort();
  final FakePrinter printer = FakePrinter();

  /// "مشاركة PDF".
  final FakePrinter pdf = FakePrinter();
  final PrinterSettingsStore printerStore = PrinterSettingsStore(
    FakeCachingServices(),
  );

  /// The session of the last [install].
  late SessionCubit session;

  /// Same token store, a different repo (for example a slow one).
  AuthHarness withRepo(AuthRepo other) =>
      AuthHarness._(tokens, expiry, other, repo);

  /// Registers everything in get_it and, unless [restore] is false,
  /// restores the stored session after the first frame: like the app, the
  /// first frame is the splash (real start-up has I/O latency), so the
  /// splash -> home transition matches the golden images.
  SessionCubit install(AppConfig config, {bool restore = true}) {
    final authRepo = _repoOverride ?? repo;
    sl.allowReassignment = true;
    addTearDown(sl.reset);
    session = SessionCubit(authRepo, expiry);
    final customers = FakeCustomersRepo(
      permissions: () async => session.state.user?.permissions ?? const {},
      latency: Duration.zero,
    );
    sl
      ..registerSingleton<AppConfig>(config)
      ..registerSingleton<TokenService>(tokens)
      ..registerSingleton<SessionExpiry>(expiry)
      ..registerSingleton<AuthRepo>(authRepo)
      ..registerSingleton<SessionCubit>(session)
      ..registerFactory<LoginCubit>(() => LoginCubit(authRepo, session))
      // Customers tab: the in-memory repo with no latency, checking the
      // signed-in user's permissions as the server would.
      ..registerSingleton<CustomersRepo>(customers)
      ..registerSingleton<CustomerAdminRepo>(customers)
      // The 13,000 rate, no latency.
      // The Laravel catalog (products tab): 67 active fake products.
      ..registerSingleton<CatalogReader>(
        FakeCatalogRepo(latency: Duration.zero),
      )
      ..registerSingleton<ExchangeRateRepo>(
        FakeExchangeRateRepo(latency: Duration.zero),
      );
    // Sales: the Laravel draft flow played in memory for the signed-in
    // user, over the Laravel fake catalog; the device keeps the draft id.
    final sales = FakeSalesRepo(
      user: () => session.state.user,
      customer: customers.peek,
      latency: Duration.zero,
      // A fixed time, so receipts in goldens never change.
      now: () => DateTime.utc(2026, 12, 9, 10, 15),
    );
    sl
      ..registerSingleton<SaleDraftIdStore>(SaleDraftIdStore(draftCache))
      ..registerSingleton<SaleDraftRepo>(sales)
      ..registerSingleton<InvoiceReader>(sales)
      ..registerSingleton<ReturnsRepo>(sales)
      ..registerSingleton<DailySalesRepo>(sales)
      ..registerSingleton<DebtsRepo>(sales)
      // Scan: image similarity over the same fake catalog, no latency.
      ..registerSingleton<RecognitionRepo>(
        FakeRecognitionRepo(latency: Duration.zero),
      )
      ..registerSingleton<ConnectionService>(connection)
      ..registerSingleton<CameraPermissionService>(camera)
      ..registerSingleton<ScannerViewFactory>(scanner)
      ..registerSingleton<PhotoCameraViewFactory>(photoCamera)
      ..registerSingleton<PhotoTextReader>(photoText)
      ..registerSingleton<PhotoBarcodeReader>(photoCodes)
      ..registerSingleton<PhotoFiles>(photoFiles)
      ..registerSingleton<PhotoPicker>(photos)
      // Printing: a USB port with no real cable, and a printer that
      // answers what a test says.
      ..registerSingleton<UsbPrinterPort>(usb)
      ..registerSingleton<InvoicePrinter>(printer)
      ..registerSingleton<InvoicePrinter>(
        pdf,
        instanceName: PdfSharePrinter.instanceName,
      )
      ..registerSingleton<PrinterSettingsStore>(printerStore)
      ..registerSingleton<OcrCatalogSource>(const FakeOcrCatalog())
      // Purchases (admin): the server's 403 for a worker comes from the
      // session's permissions.
      ..registerSingleton<PurchasesRepo>(
        FakePurchasesRepo(
          latency: Duration.zero,
          isAdmin: () =>
              session.state.user?.can(Permission.managePurchases) ?? false,
        ),
      );
    registerCustomerCubits(sl);
    registerCatalogCubits(sl);
    registerInvoiceCubits(sl, clock: () => DateTime.utc(2026, 12, 9, 10, 15));
    registerScanCubits(sl);
    registerPurchasesCubits(sl);
    registerHomeCubits(sl);
    registerPrintingCubits(sl);
    if (restore) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(session.restore()),
      );
    }
    return session;
  }

  static AppConfig devConfig({bool fake = true}) => fake
      ? fakeConfig()
      : AppConfig.resolve(
          flavor: Flavor.dev,
          apiBaseUrl: 'https://api.example.com',
          useFakeData: false,
        );
}
