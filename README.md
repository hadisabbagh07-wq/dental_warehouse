# dental_warehouse

Arabic-first (RTL) mobile app for a medical and dental supplies warehouse.
Workers search products and create sales invoices; admins also manage
products, prices, purchases and customer debts. The backend is Laravel
(REST + Sanctum). Project rules live in [CLAUDE.md](CLAUDE.md).

## Requirements

- Flutter 3.50.2 stable (Dart 3.14.2)
- Android SDK for device builds (iOS is kept buildable)
- Camera (Phase 5): Android declares `CAMERA` in `AndroidManifest.xml`;
  iOS has `NSCameraUsageDescription` (Arabic) in `Info.plist`. For iOS
  builds, `permission_handler` also needs `PERMISSION_CAMERA=1` in the
  Podfile `post_install` (`GCC_PREPROCESSOR_DEFINITIONS`), otherwise the
  camera always reads as refused.
- Photo recognition (Phase 5): `camera` takes the photo, ML Kit
  (`google_mlkit_text_recognition`, Latin only) reads its text on the
  device, `mobile_scanner` looks for a code on it, and `image` shrinks
  the upload to a 1024 px JPEG. The photo and its copy are deleted when
  the analysis ends. iOS: ML Kit needs `platform :ios, '15.5'` (or later)
  in the Podfile once one is generated; Android needs nothing extra.

## Setup

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # freezed, json, retrofit
flutter gen-l10n                                            # Arabic/English strings
```

## Run

```sh
# Dev, no backend needed (all repositories are in-memory fakes)
flutter run -t lib/main_dev.dart --dart-define=USE_FAKE_DATA=true

# Dev against a local Laravel server (Android emulator host)
flutter run -t lib/main_dev.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api

# Prod (https required)
flutter run -t lib/main_prod.dart --release --dart-define=API_BASE_URL=https://example.com/api
```

| `--dart-define` | Meaning |
| --- | --- |
| `USE_FAKE_DATA` | `true` swaps every repository for its in-memory fake |
| `API_BASE_URL` | Laravel API root; required unless `USE_FAKE_DATA=true`; prod requires https |

The dev build adds a `/gallery` route with every design-system component
(open it from Settings > أدوات المطوّر).

Demo accounts with `USE_FAKE_DATA=true`:

| Role | Email | Password |
| --- | --- | --- |
| Worker | `worker@demo.local` | `Worker123!` |
| Admin | `admin@demo.local` | `Admin123!` |

## Quality gates

```sh
tool/check.sh                 # material-import audit, format, analyze, design grep, purity, prod-build, golden hashes, tests, coverage
tool/check.sh --skip-goldens  # on macOS/Windows: goldens are generated and checked on Linux (CI)
flutter test --update-goldens --tags golden   # regenerate goldens (Linux only)
```

CI runs `tool/check.sh` on every pull request (`.github/workflows/check.yml`).

## Design system

Tokens, theme and components (CLAUDE.md v2 sections 3 and 6):

- `lib/core/constants/design/`: `KColors`, `KSpacing`, `KRadii`, `KShadows`,
  `KFonts`, the only place with raw colours, sizes and shadows.
- `lib/core/theme/`: `AppTheme.light()` / `.dark()` in `theme.dart`, and the
  `AppColors`, `AppTypography`, `AppElevation` ThemeExtensions; theme mode
  (System / Light / Dark) saved per device. Read tokens with
  `context.colors`, `context.typo`, `context.elevation`.
- `lib/core/components/`: AppButton, AppSearchField, AppTextField,
  ScanButton, StockBadge, PriceText, ProductThumb, ProductCard,
  QuantityStepper, SegmentedSwitch, CurrencyToggle, HeroSummaryCard,
  BottomPillNav, AppBottomSheet, ConfirmDialog, SectionHeader, InfoCard, EmptyState, ErrorState,
  LoadingSkeleton, PlaceholderPage.
- `lib/core/utils/responsive.dart`: layout proportions only (size classes,
  percent of width, grid columns, max width). Font sizes always come from
  the theme so system text scaling keeps working.
- `lib/features/gallery/`: the dev-only `/gallery` screen (every component,
  every state; switch theme and 130% text from the top bar). Only
  `main_dev.dart` registers it; the prod build does not contain its code.

Each component has widget tests (taps, states, 48dp targets, labels,
contrast, no overflow at 130% text) and golden images in light, dark and
130% text under `test/core/components/goldens/`.

### Goldens are the visual contract

`test/goldens.sha256` holds the SHA-256 of every golden PNG and
`tool/golden_hashes.sh` (run by check.sh) fails on any difference. Never
update a golden silently: if one must change, show before/after images for
approval, then run `flutter test --update-goldens --tags golden` and
`tool/golden_hashes.sh --write` in the same commit.

## Architecture

CLAUDE.md v2: Cubit (flutter_bloc) + get_it + Retrofit + Hive. Phase 2.5
moved the app off Riverpod; see `docs/adr/0004-cubit-get-it-retrofit-hive.md`.

```
lib/
  main_dev.dart, main_prod.dart   entrypoints per flavour (dev adds the gallery route)
  core/
    app.dart                      bootstrap() (ensureInitialized → setupDI() → runApp with MultiBlocProvider) and the App widget (MaterialApp.router + compatibility bridge)
    components/                   design-system widgets, app_shell/ (pill nav shell)
    constants/design/             K* tokens
    constants/server/             EndPoints, AppConfig, RequestConfiguration (one Dio; retries GET, and POST only with an Idempotency-Key), CachingServices (Hive)
    data/models/                  shared models: AppUserModel, CustomerModel, CustomerPageModel, PageMetaModel, ExchangeRateModel
    logic/business/               pure Dart: money/, permissions/, pricing/, customers/, validation/, invoice/ (InvoiceCalculator, PaymentPlan, IdempotencyKey), returns/ (ReturnCalculator, PaymentCorrection), recognition/ (ProductCode, ProductRecognizer, RecognitionPipeline, OCR matcher)
    logic/interceptors/           AppInterceptor (token, locale, offline, 401), safe logging
    logic/network/                ApiResult / ApiError, ErrorHandler
    logic/singleton/              setupDI() (get_it) and Statics
    services/                     TokenService (secure storage), SessionExpiry, session/ (SessionCubit), currency/ (CurrencyCubit, in Hive), exchange_rate/ (ExchangeRateCubit)
    theme/                        ThemeData light + dark, ThemeExtensions, ThemeCubit (mode in Hive)
    utils/routes/                 router.dart (GoRouter + redirect), routes.dart (paths + names), route_access.dart, nav_destinations.dart
    l10n/, utils/
  features/
    auth/                         data/models, data/requests, web_services (Retrofit), repo/, providers/login, ui/screens
    customers/                    repo/ (CustomersRepo + CustomerAdminRepo), providers/ (list, details, form cubits), ui/ (list, details, add/edit form)
    exchange_rate/                data/models, web_services, repo/ (ExchangeRateRepo, cached in Hive)
    products/                     data/models, web_services, repo/ (ProductsReader + CatalogFiltersRepo, CatalogCache, 60 fake products), providers/ (catalog, catalog_filters, product_details), ui/ (catalog screen, filter sheet, product details at /products/:id)
    invoices/                     data/models + requests, web_services, repo/ (InvoiceCreator, CustomerCreditRepo, InvoiceReader, ReturnCreator, PaymentCorrector, InvoiceAuditReader: one InvoicesRepoImpl / FakeInvoicesRepo; SaleDraftStore in Hive), providers/ (SaleDraftCubit, SaleProductSearchCubit, SaleCheckoutCubit, SaleCustomerPickerCubit, InvoicesListCubit, InvoiceDetailsCubit, SaleReturnCubit, PaymentCorrectionCubit, InvoiceAuditCubit), ui/screens (new sale, receipt at /invoices/:id/receipt, invoices list tab, details /invoices/:id, return /invoices/:id/return + receipt, correction /invoices/:id/correct, audit /invoices/:id/audit)
    scan/                         data/models (RecognitionResponseModel, ScanRequestModel, PhotoRecognitionModel), web_services (POST /products/recognize, multipart), repo/ (RecognitionRepo: RecognitionRepoImpl / FakeRecognitionRepo; BarcodeRecognizer, OcrRecognizer, ImageSimilarityRecognizer; device readers PhotoTextReader / PhotoBarcodeReader / PhotoFiles / OcrCatalogSource), providers (BarcodeScanCubit, CameraPermissionCubit, PhotoRecognitionCubit), ui (/scan, /scan/photo). Barcode lookup is ProductsReader.byCode (products/).
    home/, purchases/, settings/  ui/screens (placeholders until their phase)
    gallery/                      dev-only component gallery
```

Data flow, one direction: UI → Cubit → Repo (interface) → WebServices
(Retrofit) → Dio + interceptor → API. Repos never throw; they return
`ApiResult`. `USE_FAKE_DATA` picks the fake repo behind each interface in
`setupDI()` only.

Start-up (`bootstrap` in `lib/core/app.dart`): `ensureInitialized` → `setupDI()`
(opens the Hive box in the documents folder, registers config, token
service, Dio, repos and cubits) → `runApp`. Network rules: one Dio; `GET` is
retried (timeouts, connection errors, 5xx; at most 2 retries); a POST only
when it carries an `Idempotency-Key` (sales invoices), only on timeouts and
connection errors, with the same key; never a 4xx; offline fails fast; a
401 on an authenticated call ends the session.

`tool/check.sh` enforces: `core/logic/business` imports only pure Dart; no
Riverpod, Provider or GetX; no feature imports another feature's `ui/` or
`providers/`; the prod build reaches no dev-only code and shows no demo
accounts; goldens are byte-identical to `test/goldens.sha256`.

### Navigation and permissions

- `lib/core/utils/routes/route_access.dart`: one pure `resolveRedirect`
  decides every redirect: splash while the session is restored, login when
  signed out (remembering the page asked for), and home when a route needs
  a permission the user lacks. `Routes.required` lists the guarded routes.
  Screens navigate by name (`context.pushNamed(Routes.newSaleName)`).
- Tabs come from `navDestinationsFor(user)`; screens check
  `user.can(Permission.x)`, never the role. The server stays the authority.
- `SessionCubit` is the single source of who is signed in. A 401 on any
  authenticated request signs the user out (`SessionExpiry`).

Decisions are recorded in [docs/adr](docs/adr). The backend contract the app
expects is in [docs/api_contract.md](docs/api_contract.md).
