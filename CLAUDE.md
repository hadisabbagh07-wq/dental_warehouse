# CLAUDE.md — Dental Warehouse Mobile App (Flutter)

You are the senior Flutter engineer on this project. Read this file fully before any work.
These rules are standing instructions for every session.

---

## 1. Product context

Mobile app for a medical & dental supplies warehouse. Backend is Laravel (REST, Sanctum tokens).
The app is **Arabic-first, RTL**. One app, role-based UI:

| Role | Can do |
|---|---|
| Worker | Browse/search/filter products, create **sales** invoices, recognize products by camera, print |
| Admin | Everything Worker can + add/edit products and base prices, **purchase** invoices (from suppliers), customers & debts, see wholesale (cost) price |
| Super Admin | Uses a separate web dashboard — not in this app |

Business rules (source of truth — encode them in the domain layer, test them):

- Every product has 3 base prices **in USD**: `wholesale` (= cost, Admin-only visibility), `retail`, `student`.
- SYP price = USD price × current exchange rate (set by Super Admin, fetched from API).
- A sales invoice has a price tier (`retail` | `student`) and **snapshots** the exchange rate and every line's base price at creation time.
- A line price can be **overridden inside the invoice only**. The product's base price never changes from the invoice flow. Overridden lines are flagged (`isPriceOverridden`) and show the original price.
- A line price below cost is blocked unless the user has the `sellBelowCost` permission.
- Debts and payments are tracked in **both SYP and USD** — a customer can owe in both; a payment is recorded in one currency.
- Payment type per invoice: cash / partial / credit. Partial and credit add the remainder to the customer's debt. Warn when the customer exceeds `creditLimit`.
- Purchase invoices increase stock and are Admin-only.
- ~800 products; ~150 have no manufacturer barcode → identified by photo recognition or an internal printed label.
- Invoices print on an 80 mm Bluetooth thermal printer (ESC/POS). Arabic is printed by **rendering the receipt widget to an image** and printing the bitmap (most thermal printers can't shape Arabic text).

The server is the authority for permissions. The UI hides what a role can't do; it never relies on hiding as security.

---

## 2. Tech stack

Verify every package on pub.dev (latest stable, actively maintained, null-safe) **before** adding it, and tell me the version you chose. Never invent package names or APIs — if unsure, check the docs or ask.

- Flutter stable, Dart 3 (records, patterns, sealed classes)
- State + DI: `flutter_riverpod` (+ `riverpod_annotation`/`riverpod_generator`)
- Routing: `go_router` with role-based `redirect`
- Network: `dio` (interceptors for auth token, error mapping, logging without secrets)
- Models: `freezed` + `json_serializable`
- Secure storage: `flutter_secure_storage` (auth token only)
- Camera/scan: `mobile_scanner` (barcode), `camera` (photo), `google_mlkit_text_recognition` (OCR)
- Printing: `print_bluetooth_thermal` + `esc_pos_utils_plus` (verify first)
- i18n: `flutter_localizations` + `intl`, ARB files, Arabic default
- Lints: `very_good_analysis` (or `flutter_lints` + strict rules); `strict-casts`, `strict-inference`, `strict-raw-types` on
- Tests: `flutter_test`, `mocktail`, golden tests via `matchesGoldenFile`

---

## 3. Architecture — feature-first Clean Architecture

```
lib/
  main_dev.dart / main_prod.dart        # entrypoints per environment
  app/                                   # App widget, router, bootstrap
  core/
    design_system/                       # tokens, theme, components (no business logic)
      tokens/                            # colors, typography, spacing, radii, shadows
      theme/                             # ThemeData light + dark, ThemeExtensions
      components/                        # AppButton, ProductCard, StockBadge, ...
    network/                             # dio client, interceptors, ApiException
    error/                               # sealed Failure hierarchy
    money/                               # Money, Currency, ExchangeRate value objects
    permissions/                         # Role, Permission, PermissionGuard
    l10n/
    utils/
  features/
    auth/ products/ scan/ invoices/ customers/ printing/ purchases/ settings/
      domain/        # entities, repository INTERFACES, use cases — pure Dart, no Flutter imports
      data/          # DTOs, remote/local data sources, mappers, repository IMPLEMENTATIONS
      presentation/  # screens, feature widgets, controllers (Notifiers)
test/                # mirrors lib/
docs/
  api_contract.md    # the endpoints we expect from Laravel (kept in sync)
  adr/               # architecture decision records
```

Dependency rule: `presentation → domain ← data`. Domain imports nothing from data, presentation, Flutter or packages other than pure-Dart ones (freezed is fine).

---

## 4. SOLID — how it applies here (mandatory, not decorative)

**S — Single Responsibility**
- Widgets render; they don't compute prices, call APIs or format money.
- Controllers (Notifiers) hold screen state and call use cases. One controller per screen/flow.
- One use case = one action: `CreateSalesInvoice`, `OverrideLinePrice`, `RecordPayment`, `RecognizeProduct`.
- Formatting (`MoneyFormatter`, `DateFormatter`) lives in its own classes.

**O — Open/Closed**
- Product recognition is a pipeline of strategies behind `abstract interface class ProductRecognizer { Future<List<RecognitionCandidate>> recognize(RecognitionInput input); }` → `BarcodeRecognizer`, `ImageSimilarityRecognizer` (server), `OcrRecognizer`. A `RecognitionPipeline` runs them in order and merges/ranks results. Adding a recognizer must not modify existing ones.
- Price tiers: `PricingPolicy` per tier; adding a tier adds a class, not an `if` chain.
- Printing: `abstract interface class InvoicePrinter` → `BluetoothThermalPrinter`, `PdfSharePrinter` (later `NetworkPrinter`).

**L — Liskov Substitution**
- Every repository has a `Fake…Repository` (in-memory, realistic sample data) and an `Api…Repository`. Both honor the same contract, including errors (return the same `Failure` types). Shared contract tests run against both.

**I — Interface Segregation**
- Split by capability: `ProductReader` (list/search/get) vs `ProductWriter` (create/update/prices). Worker flows depend only on `ProductReader`.
- `InvoiceCreator`, `InvoiceReader`, `DebtReader`, `PaymentRecorder` — no god-repository.

**D — Dependency Inversion**
- Presentation and domain depend on abstractions; concrete implementations are wired in Riverpod providers in one place per feature (`<feature>_providers.dart`).
- A `--dart-define=USE_FAKE_DATA=true` switch swaps all repositories to fakes, so the whole app runs without the backend. Tests override providers.

Pragmatism: apply SOLID where it buys testability or a real extension point. No abstraction for a single implementation that will never vary (YAGNI) — except repositories, which always get an interface (fake + API).

---

## 5. Domain modeling rules

- **Never use `double` for money.** `Money` value object: `int minorUnits` + `Currency` (USD in cents, SYP in whole lira). `ExchangeRate`: SYP per 1 USD as `int`. Conversion rounding: round half-up to 1 SYP (one place in code, tested; the owner may later change it).
- Entities are immutable (freezed). IDs are typed (`ProductId`, `CustomerId`), not raw ints, at the domain boundary.
- Errors: sealed `Failure` (`NetworkFailure`, `UnauthorizedFailure`, `ValidationFailure(fieldErrors)`, `NotFoundFailure`, `PermissionFailure`, `UnknownFailure`). Repositories return `Result<T>` (sealed `Success`/`Err`) or throw only typed exceptions mapped at the boundary — pick one approach in an ADR and use it everywhere.
- Invoice totals, overrides, debt remainder, below-cost check and credit-limit warning are pure domain functions with unit tests written **first** (TDD).

---

## 6. Design system (UI quality bar)

Visual direction: clean white surfaces, soft blue accent, rounded cards, colored stock badges, dark pill bottom nav with a blue "+" action, blue gradient summary card (see the "Design 6" mockups). Font: **IBM Plex Sans Arabic**.

Tokens (provisional, defined once in `core/design_system/tokens`):

| Token | Light | Notes |
|---|---|---|
| primary | `#3B82F6` | actions, scan button |
| primaryStrong | `#2563EB` | text on light-blue, prices |
| ink | `#111827` | text, dark pill nav, primary dark buttons |
| muted | `#6B7280` | secondary text (AA on white) |
| surface | `#FFFFFF` | |
| surfaceAlt | `#F5F7FA` / border `#EEF1F5` | inputs, tiles |
| success / warning / danger | `#15803D` / `#C2610C` / `#D63B57` with tints `#DFF6EA` / `#FFEBD6` / `#FFE4E8` | stock & debt badges |
| category tints | violet `#7C3AED`, pink `#D63B57`, mint `#15803D`, sky `#2563EB`, peach `#C2610C` | product thumbnails |

Spacing scale 4/8/12/16/20/24/32. Radii: 12 (thumbs), 16 (cards), 22 (hero/sheets), full (pills).
Provide a dark theme from the same semantic tokens. Theme mode: System / Light / Dark, persisted per device.

Hard rules:
- **No raw `Color(0x…)`, hex, magic font sizes or paddings inside `features/`.** Only tokens/theme/components. (A CI grep enforces this.)
- RTL everywhere: `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`; never `left/right`.
- Every screen handles **loading (skeleton), empty (tells the user what to do), error (what happened + retry), offline**.
- Touch targets ≥ 48dp; text contrast WCAG AA; `Semantics` labels on icon-only buttons; supports text scaling up to 1.3 without overflow.
- Prices use tabular figures. SYP formatted `188,500 ل.س`, USD `$49.92`.
- Copy: plain Arabic, buttons say exactly what happens ("حفظ وطباعة", not "تأكيد").
- A **component gallery** screen (dev-only route `/gallery`) shows every component in all states, light and dark.

---

## 7. Testing & quality gates (run before saying "done")

- `dart format --set-exit-if-changed .`
- `flutter analyze` → zero issues
- `flutter test` → all green
- Domain: unit tests first (red → green → refactor). Target ≥ 90% coverage on `domain/`.
- Components: widget tests + golden tests (light, dark, RTL).
- Each feature: widget tests for its screens using fake repositories.
- One integration test for the critical flow: search product → add to invoice → override price → partial payment → print (fake printer).
- Never delete or skip a failing test to get green. Explain the failure, fix the cause.

Provide `tool/check.sh` that runs all gates (format, analyze, test, no-raw-colors grep) and use it.

---

## 8. Security

- Auth token only in `flutter_secure_storage`. Never log tokens, passwords or full request bodies.
- Base URL and flags via `--dart-define` per environment (dev/prod). No secrets in the repo.
- Validate API responses at the DTO boundary; map unknown/invalid data to `Failure`, don't crash.
- Camera/Bluetooth permissions requested in context with a clear Arabic explanation; handle denial gracefully.

---

## 9. How you work (process)

1. **Plan before code.** For each task, post a short plan: files to create/change, interfaces, tests, risks. Wait for my approval on anything structural.
2. **Small vertical slices.** One slice = domain + data + presentation + tests for one capability. Commit after each slice (Conventional Commits: `feat(invoices): …`).
3. **Run `tool/check.sh` after every slice** and paste the summary. Don't claim it passes without running it.
4. **Don't invent backend endpoints.** Use the fake repositories and document the expected contract in `docs/api_contract.md` (method, path, request, response, errors). I'll align Laravel to it.
5. Don't add packages, change architecture or the design tokens without telling me why.
6. Record non-obvious decisions as short ADRs in `docs/adr/`.
7. Keep `README.md` current: setup, run commands (`flutter run -t lib/main_dev.dart --dart-define=USE_FAKE_DATA=true`), architecture overview.
