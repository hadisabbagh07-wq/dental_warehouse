# dental_warehouse

Arabic-first (RTL) mobile app for a medical and dental supplies warehouse.
Workers search products and create sales invoices; admins also manage
products, prices, purchases and customer debts. The backend is Laravel
(REST + Sanctum). Project rules live in [CLAUDE.md](CLAUDE.md).

## Requirements

- Flutter 3.50.2 stable (Dart 3.14.2)
- Android SDK for device builds (iOS is kept buildable)

## Setup

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # freezed, json, riverpod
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
tool/check.sh                 # material-import audit, format, analyze, tests (incl. goldens), design grep, domain purity, coverage
tool/check.sh --skip-goldens  # on macOS/Windows: goldens are generated and checked on Linux (CI)
flutter test --update-goldens --tags golden   # regenerate goldens (Linux only)
```

CI runs `tool/check.sh` on every pull request (`.github/workflows/check.yml`).

## Design system

Tokens, themes and components live in `lib/core/design_system/`:

- `tokens/`: the only place with raw colours, sizes and shadows.
- `theme/`: `AppColors`, `AppTypography`, `AppElevation` ThemeExtensions;
  `AppTheme.light()` / `.dark()`; theme mode (System / Light / Dark) saved
  per device. Read tokens with `context.colors`, `context.typo`,
  `context.elevation`.
- `components/`: AppButton, AppSearchField, ScanButton, StockBadge,
  PriceText, ProductThumb, ProductCard, QuantityStepper, SegmentedSwitch,
  CurrencyToggle, HeroSummaryCard, BottomPillNav, AppBottomSheet,
  SectionHeader, EmptyState, ErrorState, LoadingSkeleton.
- `gallery/`: the dev-only `/gallery` screen (every component, every
  state; switch theme and 130% text from the top bar).

Each component has widget tests (taps, states, 48dp targets, labels,
contrast, no overflow at 130% text) and golden images in light, dark and
130% text under `test/core/design_system/components/goldens/`.

## Architecture

Feature-first Clean Architecture (see CLAUDE.md section 3):

```
lib/
  main_dev.dart, main_prod.dart   entrypoints per flavour
  app/                            App widget, router, bootstrap, config
  core/                           design system, network, error, money, permissions, l10n, utils
  features/<feature>/
    domain/                       entities, repository interfaces, use cases (pure Dart)
    data/                         DTOs, data sources, repository implementations (fake + API)
    presentation/                 screens, widgets, controllers
```

Dependency rule: `presentation -> domain <- data`. `tool/check.sh` fails if a
`domain/` file imports Flutter, `data/` or `presentation/`.

### Navigation and permissions

- `lib/app/navigation/route_access.dart`: one pure `resolveRedirect` decides
  every redirect: splash while the session is restored, login when signed
  out (remembering the page asked for), and home when a route needs a
  permission the user lacks. `AppRoutes.required` lists the guarded routes.
- Tabs come from `navDestinationsFor(user)`; screens check
  `user.can(Permission.x)`, never the role. The server stays the authority.
- `SessionController` is the single source of who is signed in. A 401 on
  any authenticated request signs the user out (`SessionExpiry`).

Decisions are recorded in [docs/adr](docs/adr). The backend contract the app
expects is in [docs/api_contract.md](docs/api_contract.md).
