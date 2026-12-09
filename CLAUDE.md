# CLAUDE.md — Dental Warehouse Mobile App (Flutter) — v2 (Cubit + Retrofit)

You are the senior Flutter engineer on this project. Read this file fully before any work.
These rules are standing instructions for every session. v2 replaces the Riverpod architecture
of v1; business rules, design system, testing and security rules are unchanged.

---

## 1. Product context

Mobile app for a medical & dental supplies warehouse. Backend is Laravel (REST, Sanctum tokens).
The app is **Arabic-first, RTL**. One app, role-based UI:

| Role | Can do |
|---|---|
| Worker | Browse/search/filter products, create **sales** invoices, recognize products by camera, print, add/edit customers' basic data |
| Admin | Everything Worker can + add/edit products and base prices, **purchase** invoices, credit limits, debts & payments, delete customers, see wholesale (cost) price |
| Super Admin | Uses a separate web dashboard — not in this app |

Business rules (encode them in pure-Dart logic, test them first):

- Login is **email + password**. No self-service password reset; Admin resets from the dashboard.
- Every product has 3 base prices **in USD**: `wholesale` (= cost, Admin-only visibility), `retail`, `student`.
- SYP price = USD price × current exchange rate (set by Super Admin, fetched from API).
- A sales invoice has a price tier (`retail` | `student`) and **snapshots** the exchange rate and every line's base price at creation.
- A line price can be **overridden inside the invoice only**; the product's base price never changes from the invoice flow. Overridden lines are flagged and show the original price.
- A line price below cost is blocked unless the user has the `sellBelowCost` permission.
- Debts and payments are tracked in **both SYP and USD**; a payment is recorded in one currency.
- Payment type: cash / partial / credit. Partial and credit add the remainder to the customer's debt. Warn when the customer exceeds `creditLimit`.
- Customer fields: name, type [clinic | dentist | student | other], phone, phone2?, city/address, clinic or university name, notes. Admin-only: credit limit, debt details, delete.
- Purchase invoices increase stock and are Admin-only.
- ~800 products; ~150 without manufacturer barcode → photo recognition or an internal printed label.
- 80 mm Bluetooth thermal printer (ESC/POS). Arabic is printed by **rendering the receipt widget to an image** and printing the bitmap.

The server is the authority for permissions. Hiding UI is never the security control.

---

## 2. Stack

Verify every package on pub.dev (latest stable, maintained, null-safe) before adding it and state the version. Never invent package names or APIs.

- State: `flutter_bloc` — **Cubit only** (no ChangeNotifier / Provider / Riverpod / GetX) + `freezed` sealed states
- Network: `dio` + `retrofit` (+ `retrofit_generator`), `json_serializable`
- DI: `get_it`
- Local cache: `hive_ce` only, opened with the `path_provider` documents folder. **Not** `hive_ce_flutter` (it imports `package:flutter/material.dart`). One local store: theme mode and other device settings live in the Hive box too; no `shared_preferences`. Auth token **only** in `flutter_secure_storage`
- Navigation: `go_router` (no `Navigator.push`)
- Utils: `connectivity_plus`, `path_provider`. Layout proportions come from our own `core/utils/responsive.dart` (see §6); `responsive_sizer` is not used (unmaintained since March 2024, ADR-0004).
- UI: `material_ui` (Flutter's decoupled Material package), `meta`
- Camera/scan/print (later phases): `mobile_scanner`, `camera`, `google_mlkit_text_recognition`, `print_bluetooth_thermal`, `esc_pos_utils_plus` — for each, check whether it still imports `package:flutter/material.dart` and apply the official compatibility bridge if needed (check.sh enforces this).
- i18n: `flutter_localizations` + `intl`, ARB files, Arabic default
- Dev: `build_runner`, `retrofit_generator`, `json_serializable`, `freezed`, `bloc_test`, `mocktail`; keep the current strict lint config (stricter than `flutter_lints`).

After changing any model / state / web service run:
`dart run build_runner build --delete-conflicting-outputs`

---

## 3. Folder structure (do not deviate)

```
lib/
├── main_dev.dart / main_prod.dart  # ensureInitialized → setupDI() → init services → runApp
├── core/
│   ├── components/                 # shared reusable widgets (the design-system components)
│   ├── constants/
│   │   ├── design/                 # k_colors.dart, k_spacing.dart, k_radii.dart, k_shadows.dart, k_fonts.dart, k_keys.dart, k_strings.dart
│   │   └── server/
│   │       ├── end_points.dart     # host (from --dart-define) + every path as static const String
│   │       ├── request_configuration.dart  # single Dio instance + retry()
│   │       ├── caching_services.dart       # typed wrapper over the Hive box
│   │       └── app_config.dart     # flavour + USE_FAKE_DATA from --dart-define
│   ├── data/models/                # models shared by 2+ features
│   ├── logic/
│   │   ├── business/               # PURE DART rules: money/, pricing/, invoice_calculator/, permissions/
│   │   ├── interceptors/interceptor.dart   # auth header, locale, connectivity, 401 → logout
│   │   ├── network/
│   │   │   ├── api_result.dart     # sealed ApiResult<T> { Success(T data), Failure(ApiError) }
│   │   │   └── error_handler.dart  # DioException / status codes → ApiError(message, code, fieldErrors)
│   │   └── singleton/
│   │       ├── singleton.dart      # setupDI(): Hive init, open boxes, register everything in GetIt
│   │       └── statics.dart        # short accessors (UI/bootstrap only — see §4)
│   ├── services/                   # session, permissions, validation, printing (later)…
│   ├── l10n/                       # ARB files + generated AppLocalizations (gen-l10n needs one folder)
│   ├── app.dart                    # root App widget (MaterialApp.router + compatibility bridge)
│   ├── theme/theme.dart            # light + dark ThemeData, text styles, ThemeExtensions
│   └── utils/
│       ├── routes/router.dart      # GoRouter config + role-based redirect
│       ├── routes/routes.dart      # route path/name constants
│       └── responsive.dart         # MediaQuery size classes, % of width, grid columns
└── features/
    ├── <feature>/                  # snake_case: auth, customers, products, invoices, scan, purchases, settings…
    │   ├── data/
    │   │   ├── models/             # <name>_model.dart (responses)
    │   │   └── requests/           # <name>_request.dart (request bodies)
    │   ├── web_services/           # <feature>_web_services.dart (Retrofit)
    │   ├── repo/                   # <feature>_repo.dart (abstract) + <feature>_repo_impl.dart + fake_<feature>_repo.dart
    │   ├── providers/
    │   │   └── <cubit_name>/       # <cubit_name>_cubit.dart + <cubit_name>_state.dart
    │   └── ui/
    │       ├── screens/            # <name>_screen.dart
    │       └── widgets/            # <name>_widget.dart
    └── gallery/                    # DEV ONLY: component gallery; imported by main_dev.dart only
```

Rules:
- Folder names are plural (screens, widgets, providers, models, requests, web_services).
- No code outside `core/` and `features/` except entrypoints and generated files.
- A feature never imports another feature's `ui/` or `providers/`. Shared things go to `core/`.
- One cubit per subfolder under `providers/`.
- `core/logic/business/` imports **only pure Dart** (no Flutter, dio, hive, get_it). check.sh enforces this.
- `features/gallery/` is dev-only: only `main_dev.dart` registers its route, so `main_prod.dart` never imports its code. check.sh walks the prod import graph to prove it.

Data flow (one direction only):
`UI → Cubit → Repo (interface) → WebServices (Retrofit) → Dio + Interceptor → API`

---

## 4. SOLID in this architecture (mandatory)

**S — Single Responsibility**
- Widgets render only. No business logic, API calls or caching inside widgets.
- Cubit = screen/flow state; it calls repos and pure business functions. No try/catch, no UI code, no direct storage access.
- Repo = data access + error mapping. Never throws; always returns `ApiResult<T>`.
- Money/price/invoice math lives in `core/logic/business/`, not in cubits or widgets.

**O — Open/Closed**
- Product recognition: `abstract interface class ProductRecognizer` with `BarcodeRecognizer`, `ImageSimilarityRecognizer`, `OcrRecognizer`; a `RecognitionPipeline` runs and ranks them. New recognizer = new class, no edits to existing ones.
- Pricing: one `PricingPolicy` per tier. Printing: `InvoicePrinter` → `BluetoothThermalPrinter`, `PdfSharePrinter`.

**L — Liskov Substitution**
- Every repo is an **abstract class** with two implementations: `<Feature>RepoImpl` (Retrofit) and `Fake<Feature>Repo` (in-memory, realistic data). Both honor the same contract, including the same `ApiError` codes. Shared contract tests run against both.
- (This deliberately extends the template, which shows a concrete repo: the interface is what makes `USE_FAKE_DATA` and tests possible.)

**I — Interface Segregation**
- Split repos by capability where roles differ: `ProductsReader` vs `ProductsWriter`; `CustomersRepo` vs `DebtsRepo`; `InvoiceCreator` vs `InvoiceReader`. Worker cubits depend only on what they use.

**D — Dependency Inversion**
- Cubits receive repo **interfaces** via constructor. `setupDI()` registers `RepoImpl` or `FakeRepo` behind the interface depending on `--dart-define=USE_FAKE_DATA`.
- `statics.dart` global accessors are allowed in UI/bootstrap code only — never inside repos, cubits or business logic (use constructor injection so tests can pass fakes).

DI lifetimes: WebServices / Repos = `registerLazySingleton`; Cubits = `registerFactory`, except app-wide cubits (`SessionCubit`, `ThemeCubit`, `ExchangeRateCubit`) = lazySingleton provided at the top with `MultiBlocProvider`.

Pragmatism: no abstraction for something with one implementation that will never vary — except repos, which always get an interface.

---

## 5. Layer rules

- **EndPoints:** `static const host = String.fromEnvironment('API_BASE_URL');` — never a hardcoded URL. Paths as `static const String`.
- **Models / requests:** immutable, `@JsonSerializable()`, nullable where the API may omit, `@JsonKey(name: 'snake_key')`. Validate at the boundary; invalid data → `ApiError`, never a crash.
- **retry():** only on timeouts / connection errors / 5xx, and **only for idempotent requests (GET)**. Never auto-retry a POST that creates money records (invoice, payment, purchase) unless it carries an `Idempotency-Key` header the backend honors — otherwise a retry can create a duplicate invoice. Never retry 4xx.
- **Auth token:** saved by the auth repo / session service into `flutter_secure_storage`, not by the cubit. Never log tokens, passwords or full request bodies.
- **States:** freezed sealed, concrete types, no generic `<T>`. Every screen state covers initial / loading / success / empty / failure.
- Never decide success by comparing server message strings; use status codes / fields.
- **Navigation:** all routes in `router.dart`, names from `routes.dart`, `context.goNamed / pushNamed`; auth + role redirect in GoRouter `redirect`.
- **Hive cache:** product catalog and exchange rate are cached for fast search and offline viewing; cache keys in `KKeys`. Never cache the auth token in Hive.

Money (pure Dart, `core/logic/business/money/`):
- **Never `double` for money.** `Money(int minorUnits, Currency)` — USD in cents, SYP in whole lira. `ExchangeRate` = SYP per 1 USD as `int`. Rounding: half away from zero to 1 SYP, in one place, tested.

---

## 6. Design system

Visual direction: "Design 6" — clean white surfaces, soft blue accent, rounded cards, colored stock badges, dark pill bottom nav with a blue "+" action, blue gradient summary card. Font: **IBM Plex Sans Arabic**.

- Tokens live in `core/constants/design/` (`KColors`, `KSpacing`, `KRadii`) and `core/theme/theme.dart` (text styles, light + dark). Keep the current values, including the AA fixes already approved (buttons `#2563EB`, darker badge text, 14px minimum for small grey text).
- `core/utils/responsive.dart` (`context.screenSize`, `widthPercent`, `gridColumns`, `constrainedWidth`) is for **layout proportions only** (widths, grid columns, max widths). Font sizes come from the theme type scale so the system text-size setting still works; spacing and radii come from `KSpacing` / `KRadii`.
- **No raw colors, hex, magic font sizes or paddings inside `features/`.** check.sh greps for this.
- RTL everywhere: `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`; never `left/right`.
- Every screen: loading skeleton, empty state (tells the user what to do), error (what happened + retry), offline banner.
- Touch targets ≥ 48dp; WCAG AA contrast; `Semantics` labels on icon-only buttons; no overflow at 1.3× text scale.
- Prices use tabular figures: `188,500 ل.س`, `$49.92`.
- Plain Arabic copy; buttons say exactly what happens ("حفظ وطباعة").
- Screens compose widgets; any widget over ~80 lines or reused moves to `ui/widgets/` (or `core/components/` if shared).
- Dev-only `/gallery` route shows every component in all states, light and dark. Its route and code are excluded from the prod build (tested).

---

## 7. Naming

- Files snake_case. Suffixes: `_screen`, `_widget`, `_cubit`, `_state`, `_repo`, `_repo_impl`, `_web_services`, `_model`, `_request`.
- Classes PascalCase matching the file name. Constants classes prefixed with `K` (`KColors`, `KKeys`).

---

## 8. Testing & quality gates (run before saying "done")

`tool/check.sh` must pass locally and in CI:
- `dart format --set-exit-if-changed .`
- `flutter analyze` → zero issues
- `flutter test` → all green
- no raw design values in `lib/features`
- `core/logic/business` imports only pure Dart
- no dependency imports `package:flutter/material.dart` without the bridge
- prod build contains no demo-account UI and no dev-only code (gallery)
- a feature never imports another feature's `ui/` or `providers/`
- every golden PNG matches `test/goldens.sha256`

Tests:
- Business logic: unit tests first (red → green → refactor), ≥ 90% coverage.
- Cubits: `bloc_test` for every state transition, with fake repos (mocktail where needed).
- Repos: contract tests run against both `RepoImpl` (mocked Dio/WebServices) and `FakeRepo`.
- Components: widget + golden tests (light, dark, RTL). **Goldens are the visual contract — a refactor must not change them.**
- **Never update a golden silently.** If one must change legitimately, stop and show Saleh before/after images first; only after approval run `--update-goldens` and `tool/golden_hashes.sh --write` in the same commit.
- One integration test per critical flow (later: search → invoice → override → partial payment → print with a fake printer).
- Never delete or skip a failing test to get green.

---

## 9. Security

- Token only in `flutter_secure_storage`; 401 → interceptor clears session and redirects to login.
- `API_BASE_URL` and flags via `--dart-define` per environment. No secrets in the repo.
- Camera / Bluetooth permissions requested in context with a clear Arabic explanation; handle denial.

---

## 10. Adding a feature (checklist)

1. Add paths to `EndPoints` and document them in `docs/api_contract.md`.
2. Create `data/requests` + `data/models`.
3. Create `web_services` (Retrofit).
4. Create the repo interface, `RepoImpl` returning `ApiResult<T>`, and `FakeRepo`.
5. Pure business rules → `core/logic/business/` with tests first.
6. Create `providers/<cubit>/` cubit + freezed state, with `bloc_test`.
7. Register WebServices, Repo (impl or fake) and Cubit in `setupDI()`.
8. Build `ui/screens` + `ui/widgets`, then add the route.
9. Run build_runner, then `tool/check.sh`.

## 11. How you work

1. Plan before code; wait for approval on anything structural.
2. Small vertical slices, one PR per slice, Conventional Commits.
3. Run `tool/check.sh` after every slice and paste the summary.
4. Don't invent backend endpoints — fake repos + `docs/api_contract.md`.
5. Don't add packages or change architecture/tokens without saying why. Record decisions as ADRs in `docs/adr/`.
6. Keep `README.md` current (setup, run commands, architecture overview).
