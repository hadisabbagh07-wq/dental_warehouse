# dental_warehouse

Arabic-first (RTL) mobile app for a medical and dental supplies warehouse.
Workers browse and scan products, sell through the server's draft
invoice, print receipts and add customers; admins also see every invoice,
edit line prices, take debt payments and returns, add products and their
photos, record purchases and manage customers.
Super admins use the web dashboard only. The backend is Laravel (REST +
Sanctum) and computes every amount; the app only parses and shows them.
Project rules live in [CLAUDE.md](CLAUDE.md); the API the app calls is in
[docs/api_contract.md](docs/api_contract.md) (ADR-0005). Sellers and admins
have a short Arabic guide: [docs/user_guide_ar.md](docs/user_guide_ar.md).

## Requirements

- Flutter 3.50.2 stable (Dart 3.14.2)
- Android SDK with the API 37 platform (`platforms;android-37.0`) for device builds (iOS is kept buildable)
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

The shop details on the printed receipt (name, phone, address, return policy)
are in `lib/core/constants/design/receipt_branding.dart`. The printer is chosen on each
device in Settings > الطابعة; `docs/printing-testing.md` is the check with a real one.

The dev build adds a `/gallery` route with every design-system component
(open it from Settings > أدوات المطوّر).

Demo accounts with `USE_FAKE_DATA=true`:

| Role | Email | Password |
| --- | --- | --- |
| Worker | `worker@demo.local` | `Worker123!` |
| Admin | `admin@demo.local` | `Admin123!` |
| Super admin (refused: dashboard only) | `super@demo.local` | `Super123!` |

## Release APK

The "Build release APK" workflow (`.github/workflows/release-apk.yml`) builds
and signs the prod APK for arm64 phones on GitHub, so no local Android setup
is needed.

One-time setup, in the repository's Settings > Secrets and variables > Actions:

| Kind | Name | Value |
| --- | --- | --- |
| Variable | `PROD_API_BASE_URL` | the Laravel API root, `https://…/api/v1` |
| Secret | `ANDROID_KEYSTORE_BASE64` | the keystore file as base64 (below) |
| Secret | `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| Secret | `ANDROID_KEY_ALIAS` | `sahli` |
| Secret | `ANDROID_KEY_PASSWORD` | the key password (the same as the keystore password for a PKCS12 keystore) |

To copy the keystore as base64 on Windows, in PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\sahli.jks")) | Set-Clipboard
```

Paste it as the secret's value. Never commit the keystore, and keep a backup
of it and its passwords: Android only installs an update signed with the same key.

To build and install:

1. Raise `version` in `pubspec.yaml` (`1.0.3+4` to `1.0.4+5`) and merge it.
2. Actions > Build release APK > Run workflow, on `main`.
3. When the run is green, open it and download `sahli-<version>-<short sha>.apk`
   from Artifacts at the bottom. It is kept for 7 days. The repository is
   public, so anyone signed in to GitHub can download it too.
4. Copy it to the phone and open it.

Without the `ANDROID_*` values, `flutter build apk --release` on your own
machine still works and signs with the debug key (use JDK 21, as Android
Studio does: Android lint crashes on 17). A phone that has a build
signed with another key must uninstall it first.

## Quality gates

```sh
tool/check.sh                 # material-import audit, format, analyze, design grep, purity, prod-build, EndPoints in api_contract.md, golden hashes, tests, test-count floor, coverage
tool/check.sh --skip-goldens  # on macOS/Windows: goldens are generated and checked on Linux (CI)
flutter test --update-goldens --tags golden   # regenerate goldens (Linux only)
```

CI runs `tool/check.sh` on every pull request (`.github/workflows/check.yml`), and builds the dev debug APK on main and on pull requests that touch `android/` or the packages (`.github/workflows/android.yml`). Docs-only changes skip both.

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

CLAUDE.md v2: Cubit (flutter_bloc) + get_it + Retrofit + Hive (ADR-0004);
the Laravel contract and server-side money in ADR-0005; thermal printing in
ADR-0009.

```
lib/
  main_dev.dart, main_prod.dart   entrypoints per flavour (dev adds the gallery route and registers fakes)
  core/
    app.dart                      bootstrap() and the App widget (MaterialApp.router + compatibility bridge)
    components/                   design-system widgets, app_shell/ (pill nav shell)
    constants/design/             K* tokens, k_price_labels.dart (main category key -> price names)
    constants/server/             EndPoints, AppConfig, RequestConfiguration (one Dio; retries GET only), CachingServices (Hive)
    data/models/                  shared models: BaseResponse, PageData, MoneyPair, ProductModel, CategoryModel, CustomerModel, AppUserModel, ExchangeRateModel
    logic/business/               pure Dart: money/ (parse + format only), pricing/ (price names, 25% warning), permissions/, validation/, invoice/ (invoice number, return settlement), recognition/
    logic/interceptors/           AppInterceptor (token, locale, offline, 401), safe logging
    logic/network/                ApiResult / ApiError, ErrorHandler (Laravel envelope), apiCall()
    logic/singleton/              setupDI() (get_it), fake_repos.dart (dev only) and Statics
    services/                     TokenService (secure storage), SessionExpiry, session/, currency/, exchange_rate/, camera_permission/
    theme/, l10n/, utils/         ThemeData + ThemeCubit, ARB strings, routes/ (router, routes, route_access, nav_destinations), MoneyFormatter
  features/
    auth/                         login, roles, super_admin refused (token revoked)
    customers/                    list, details, add/edit; repo CustomersRepo (impl + fake)
    exchange_rate/                GET /exchange-rates/current, cached in Hive
    products/                     CatalogReader (impl + fake, cached in Hive), catalog, filter sheet, details (/products/:id)
    invoices/                     SaleDraftRepo, InvoiceReader, ReturnsRepo, DebtsRepo (SalesRepoImpl / FakeSalesRepo); the sale on the server draft (/invoices/new, which offers a sale left open first) + receipt, invoices list and search, details (/invoices/:id), returns (/invoices/:id/return), "تسديد دين" (/invoices/:id/pay) + payment receipt, customer account (/customers/:id/account, admin)
    scan/                         barcode scanner (/scan), photo recognition (/scan/photo) via RecognitionPipeline and POST /products/identify
    home/, purchases/, settings/  home and settings; purchases is a placeholder
    gallery/                      dev-only component gallery
```

Data flow, one direction: UI → Cubit → Repo (interface) → WebServices
(Retrofit) → Dio + interceptor → API. Repos never throw; they return
`ApiResult`. `USE_FAKE_DATA` picks the fake repo behind each interface in
`setupDI()` only; `main_prod.dart` never imports a fake.

Start-up (`bootstrap` in `lib/core/app.dart`): `ensureInitialized` → `setupDI()`
(opens the Hive box in the documents folder, registers config, token
service, Dio, repos and cubits) → `runApp`. Network rules: one Dio; only
`GET` is retried (timeouts, connection errors, 5xx; at most 2 retries).
POST / PUT / PATCH / DELETE are never retried, by the app or for the user:
the backend has no `Idempotency-Key` yet, so a retry could create a
duplicate invoice, payment or return. Never a 4xx; offline fails fast; a
401 or `403 account_disabled` on an authenticated call ends the session.

`tool/check.sh` enforces: `core/logic/business` imports only pure Dart; no
Riverpod, Provider or GetX; no feature imports another feature's `ui/` or
`providers/`; the prod build reaches no dev-only code and shows no demo
accounts; every `EndPoints` path is in `docs/api_contract.md`; goldens are
byte-identical to `test/goldens.sha256`; the number of tests that ran
equals `tool/test_count_floor.txt`.

### Navigation and permissions

- `lib/core/utils/routes/route_access.dart`: one pure `resolveRedirect`
  decides every redirect: splash while the session is restored, login when
  signed out (remembering the page asked for), and home when a route needs
  a permission the user lacks. `Routes.required` lists the guarded routes.
  Screens navigate by name (`context.pushNamed(Routes.newSaleName)`).
- Tabs come from `navDestinationsFor(user)`; screens check
  `user.can(Permission.x)`, never the role. The server stays the authority.
- `SessionCubit` is the single source of who is signed in. A 401 on any
  authenticated request signs the user out (`SessionExpiry`); so does
  `403 account_disabled`, and the login screen then says why.

Decisions are recorded in [docs/adr](docs/adr). The backend contract the app
expects is in [docs/api_contract.md](docs/api_contract.md).
