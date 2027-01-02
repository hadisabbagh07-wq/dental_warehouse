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
| Worker (`worker`) | Browse/search/filter products, sell through the server draft flow (add, quantity, switch a line's price, finalize full or debt, cancel their own draft), recognize products by camera, print, connect the printer, list and add customers, see **only their own** invoices |
| Admin (`admin`) | Everything Worker can + see **all** invoices, edit line prices (25% warning), returns, debt payments ("تسديد دين"), payment status, add products, product photos, a product's barcode, box texts, units and stock count, purchases, edit/delete customers, a customer's account, change the printer's paper width and cash drawer |
| Super Admin (`super_admin`) | Uses the web dashboard only. After login the app revokes the token (`POST /auth/logout`), stores nothing and shows "هذا الحساب مخصص للوحة التحكم" |

The API contract is the backend's Postman collection (v14), written down in `docs/api_contract.md`
(ADR-0005, ADR-0006, ADR-0008). The server computes and rounds every amount; the app only parses and shows them.

Business rules:

- Login is **email + password**. No self-service password reset; the dashboard resets passwords.
- Permissions are derived from the role in **one place** (`core/logic/business/permissions/`); there is no server permission list. A worker never sees an action the role table above does not give them. Admins never see cancel on a final invoice and cannot edit a finalized invoice (`invoice_edit_forbidden`).
- A worker opening another worker's invoice gets `403`: show "هذه الفاتورة لبائع آخر". Any other `403` shows the server message.
- Every product has 2 prices, each a `MoneyPair {usd, syp}` from the server: `prices.first`, `prices.second`. SYP comes rounded to the nearest 10, except the price of a product priced in SYP (`price_currency: syp`), which stays exactly as typed. A tier in `missing_prices` has no price: it is sent as 0, shown as "غير محدد" and cannot be sold (`price_missing`). **Cost is never shown or cached, for any role**: the admin enters `cost_price` when adding a product and `unit_cost` on purchase lines, and the app never displays cost afterwards (purchase screens hide `unit_cost`, `line_total` and `total`). Inactive products are hidden from the catalog and the sale.
- Units (v15): a product may have up to 3 units (`units[]`), one of them the base (`is_base`, factor 1). `units[].id` is sent as `product_unit_id`, never `unit_id`. When there are several, "+" and the scanner ask "اختر الوحدة" (base first; a worker too); a unit's own barcode (`matched_unit`) picks it without asking. Each unit has its own line ("2 علبة", the price of a box); the line's unit button switches it at the list price of the new unit. `unit_draft_only`, `unit_already_in_invoice` and `unit_changed` show the server message. Stock is shown split (`stock_breakdown`: "4 علب و3 قطع"), "نفدت الكمية" is in base units. A return keeps the line's unit. Purchases take any unit. The receipt prints the unit under the quantity. A product without units looks as before.
- Units editor (admin, `editProductUnits`): in "إضافة منتج" and "وحدات المنتج": base unit, up to 2 bigger ones with factor, two prices (may stay empty) and barcode by camera. The base unit's prices and barcode are the product's own. `base_unit_locked` shows the server message. No discounts from the app.
- Categories: the six main categories have a fixed `key` (`human | labs | dental | pharmacists | braces | medical_devices`); subcategories have `key: null`. Main key = `category.key ?? category.parent?.key`.
- Price labels: **one** pure function (`priceLabelsFor`): the product's, search result's or line's own `first_price_label` / `second_price_label`, then the category's own `first_price_label` / `second_price_label` from the server, then its parent's (shown as sent), then **one** built-in table (`KPriceLabels` in `core/constants/design/`), Arabic text in ARB, never in widgets: human طبيب / عموم; dental طبيب / طالب; labs طبيب / عموم; pharmacists, braces, medical_devices صيدلي / عموم; null or unknown "سعر 1" / "سعر 2" (last resort only). **The UI never shows "السعر الأول" / "السعر الثاني"**: `first` / `second` are API values only. Product cards, details, catalog filters and sale lines all use the category names; invoice lines are named from `items[].category_key`; when it is null the repo uses the cached product.
- Customers have **no type** and no visible price tier (Saleh, 2026-12-22). The server requires `price_tier` on a customer: the app always sends `first` and never shows it.
- Line price: **the seller chooses it by hand**. Every new line starts on `first`; nothing about the customer changes it. Each line has its own `price_tier` (`PATCH /invoices/draft/{id}/items/{item} {price_tier}`) and its own switch. `PATCH /invoices/{id} {price_tier}` moves **every** line, so the app never sends it.
- A sale is a **server draft** (`/invoices/draft`): items, the price tier and line prices change on the server; the screen renders only server totals; the device keeps only the draft id; offline disables editing. Items added to a draft lower stock at once. The catalog adds to the same draft ("+" on a card, then a stepper; a bar shows the server total): browsing never opens a draft, the first product does; one request at a time, taps on one product merge into the last quantity. The sale's scanner adds each barcode at once on the server (`POST /invoices/{id}/scan`), with "تراجع"; when the server is not sure the seller picks a candidate. Each line shows the name of its price. Changing the customer never changes a price: the app sends only `customer_id`. A draft expires after 120 minutes (`expires_at`) and answers `draft_not_found`; the sale then says "انتهت صلاحية هذه الفاتورة" and opens nothing until "فاتورة جديدة" is tapped. The seller may cancel their own draft (reason optional). Drafts are not invoices (v17): no list, filter or debts screen shows a draft or a cancelled draft, and there is no drafts screen. The one way back is the new-sale screen: when the seller has an open draft with products (kept on the device, else found on the server; an admin's too: only their own) it offers "متابعة الفاتورة المفتوحة" and "إلغاؤها" first. The catalog's bar opens the sale directly.
- Finalize offers only "مدفوعة" (`payment_mode: full`) or "دين" (`debt`, needs a customer: `customer_required`), in `payment_currency` usd | syp, `payment_method` always `cash`: the sheet has no method choice (Saleh, 2027-01-02); card and bank_transfer stay on debt payments and payment status. **Never send `partial` or `paid_amount`.**
- 25% discount warning (admin, app only, no logging): a new unit price more than 25% below the line's list price for the line's tier opens "خصم كبير" with "تأكيد السعر" / "تعديل". Never blocks. One pure function on exact decimals. When the product has a max discount for that tier, its percent replaces the 25% and the dialog shows the server's `min_prices` and offers only "تعديل" (the server refuses with `below_min_price`).
- Below-cost prices, stock limits and the return window are enforced by the server (`below_cost`, `below_min_price`, `price_missing`, `insufficient_stock`, `return_window_closed`); the app shows the message.
- Returns (admin): tap items to return (a scan only finds the line), then reissue with a settlement (`store_credit` | `refund` + currency); the server reduces debt first. The app shows the settlement from `GET /invoices/{id}/returns`. The old invoice becomes `replaced`; the app opens the new one.
- Debts (admin): "تسديد دين" pays an invoice with `POST /invoices/{id}/payments` (the invoice keeps its number), in one or more payments; after one the status shows "مدفوعة جزئياً". `/settle` is not used.
- "الديون" (admin) on the invoices tab lists `status=final&payment_status=unpaid,partial`.
- Payment status (admin, final invoices): `PATCH /invoices/{id}/payment-status` "مدفوعة" (currency + method) or "دين" (reason optional); confirm dialogs show exact server amounts; a `422` shows the server message.
- Product photos (admin): up to 6, the first is the main one, sent as `images[]` when adding a product. On a saved product "صور المنتج" (`editProductPhotos`) adds, orders and deletes them, each change saved at once. Details show a gallery from two photos on.
- Barcode (admin, `editProductBarcode`, product details): type or scan it; `GET /products/barcode/{code}` first, and nothing is saved when another product or unit has it. Saved with `PATCH /products/{id} {barcode}` (null removes it); a unit's own barcode goes in `units`, which replaces the whole list, so it is rebuilt from a fresh read, without prices or discounts.
- Box texts ("نصوص العلبة", `recognition_texts`, up to 5): names, numbers or codes printed on the box, used only for photo recognition and local search. The Arabic `name` stays the only name on screens' lists, invoices and receipts. The OCR matcher scores each text on its own and takes the best; a text of digits or codes only matches as a compact code, like the product code. An admin (`editRecognitionTexts`) edits them in "إضافة منتج" and on the product details. After a photo that found nothing or only a weak match, the product an admin then picks offers "ربط نص العلبة بهذا المنتج": the Latin lines read, ticked by hand and correctable, are **added** to a fresh read of the list (the PATCH replaces it whole); past 5 the admin chooses what to remove. The server's `warnings[]` are shown as sent. A worker sees none of this and nothing is saved.
- Stock count (admin, `adjustStock`, product details): "العدد الفعلي" in the base unit and a required reason; the app sends the signed difference (`POST /products/{id}/stock`, `type: adjustment`, never 0) after reading the stock again, and asks to confirm again if it moved. Both need a connection.
- Purchases (admin): `POST/GET /purchases`, `GET /purchases/{id}`; lines by product id or barcode, quantity, unit cost, optional new first/second price, all for the line's unit (`product_unit_id`); `update_cost_price` on by default.
- Customer fields: name, shop name, phone, address, notes. No credit limit.
- ~800 products; lookup by barcode or product code (`/products/barcode/{code}`), type-ahead `/products/search` (online, 300 ms debounce, cached catalog offline), or by photo (`/products/identify`).
- 80 mm thermal printer (ESC/POS), chosen per device: USB (OTG cable, the counter's XP-Q838L), Bluetooth SPP, network (port 9100), or a shared PDF when there is none (ADR-0009). Every seller chooses the printer and prints a test page ("الطابعة", `connectPrinter`); only an admin changes the paper width and the cash drawer (`managePrinter`), a worker sees them read-only with "يغيّرها المدير". With none set, the receipt opens the printer setup or shares the PDF. The payment sheet has three buttons for what prints as the receipt opens: "حفظ وطباعة" (1 copy), "حفظ وطباعة نسختين" (2 identical copies, two jobs) or "حفظ فقط" (none); a debt payment prints one. "إعادة الطباعة" is on every final or replaced invoice the user can see and asks "طباعة" / "طباعة نسختين". When only the second copy fails: "طُبعت نسخة واحدة فقط" with "طباعة النسخة الثانية"; the sale is never sent again. Receipts have no QR code and their own small type scale (`KReceipt`). A failed print never changes the invoice: "الفاتورة محفوظة" with the reason, "إعادة المحاولة" and "مشاركة PDF". Arabic is printed by **rendering the receipt widget to an image** and printing the bitmap.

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
- Camera/scan/print (later phases): `mobile_scanner`, `camera`, `image_picker` (product photo, ADR-0007), `google_mlkit_text_recognition`, `pdf` + `printing` (PDF fallback) — for each, check whether it still imports `package:flutter/material.dart` and apply the official compatibility bridge if needed (check.sh enforces this). Printing uses our own `EscPosEncoder`, a small Android channel (USB, Bluetooth SPP) and `dart:io` `Socket`, no printer package (ADR-0009).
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
│   │   ├── design/                 # k_colors.dart, k_spacing.dart, k_radii.dart, k_shadows.dart, k_fonts.dart, k_keys.dart, k_strings.dart, k_receipt.dart, k_price_labels.dart (main category key → price label pair)
│   │   └── server/
│   │       ├── end_points.dart     # host (from --dart-define) + every path as static const String
│   │       ├── request_configuration.dart  # single Dio instance + retry()
│   │       ├── caching_services.dart       # typed wrapper over the Hive box
│   │       └── app_config.dart     # flavour + USE_FAKE_DATA from --dart-define
│   ├── data/models/                # models shared by 2+ features: base_response, page_data, money_pair, category, user…
│   ├── logic/
│   │   ├── business/               # PURE DART rules: money/ (parse + format only), pricing/ (price labels, 25% warning), printing/ (ESC/POS bytes), permissions/, validation/
│   │   ├── interceptors/interceptor.dart   # auth header, locale, connectivity, 401 → logout
│   │   ├── network/
│   │   │   ├── api_result.dart     # sealed ApiResult<T> { Success(T data), Failure(ApiError) }
│   │   │   ├── error_handler.dart  # DioException + error envelope → ApiError(type from status, message, code = data.error_code, fieldErrors = data.errors)
│   │   │   └── api_call.dart       # the one helper: BaseResponse<T> → ApiResult<T>
│   │   └── singleton/
│   │       ├── singleton.dart      # setupDI(): Hive init, open boxes, register everything in GetIt
│   │       └── statics.dart        # short accessors (UI/bootstrap only — see §4)
│   ├── services/                   # session, permissions, validation, printing (InvoicePrinter and its printers)…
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
- `fake_*` files (fake repos, fake data) are dev/test only: `main_prod.dart` never imports them. check.sh walks the prod import graph to prove it.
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
- Pricing: one `PricingPolicy` per tier. Printing: `InvoicePrinter` → `UsbThermalPrinter`, `NetworkThermalPrinter`, `BluetoothThermalPrinter`, `PdfSharePrinter`.

**L — Liskov Substitution**
- Every repo is an **abstract class** with two implementations: `<Feature>RepoImpl` (Retrofit) and `Fake<Feature>Repo` (in-memory, realistic data). Both honor the same contract, including the same `ApiError` codes. Shared contract tests run against both.
- (This deliberately extends the template, which shows a concrete repo: the interface is what makes `USE_FAKE_DATA` and tests possible.)

**I — Interface Segregation**
- Split repos by capability where roles differ: `ProductsReader` vs `ProductsWriter`; `CustomersRepo` vs `DebtsRepo`; `InvoiceCreator` vs `InvoiceReader`. Worker cubits depend only on what they use.

**D — Dependency Inversion**
- Cubits receive repo **interfaces** via constructor. `setupDI()` registers `RepoImpl` or `FakeRepo` behind the interface depending on `--dart-define=USE_FAKE_DATA`.
- `statics.dart` global accessors are allowed in UI/bootstrap code only — never inside repos, cubits or business logic (use constructor injection so tests can pass fakes).

DI lifetimes: WebServices / Repos = `registerLazySingleton`; Cubits = `registerFactory`, except app-wide cubits (`SessionCubit`, `ThemeCubit`, `ExchangeRateCubit`, `SaleDraftCubit`) = lazySingleton provided at the top with `MultiBlocProvider`.

Pragmatism: no abstraction for something with one implementation that will never vary — except repos, which always get an interface.

---

## 5. Layer rules

- **EndPoints:** `static const host = String.fromEnvironment('API_BASE_URL');` — never a hardcoded URL. Paths as `static const String`.
- **Models / requests:** `@JsonSerializable(fieldRename: FieldRename.snake)`, immutable (final fields, const constructors), nullable where the API may omit. Dart names are the camelCase of the Laravel keys, exactly (`productCode`, `shopName`, `usdToSyp`). Enums use `@JsonEnum` with the exact Laravel values plus the server's `*_label` field for display. `freezed` is for Cubit states only. Validate at the boundary; invalid data → `ApiError`, never a crash.
- **Envelope:** every response is `BaseResponse<T> {success, code, message, data}` (`genericArgumentFactories`); paged lists are `PageData<T> {items, pagination {currentPage, lastPage, perPage, total}}`. One helper maps `BaseResponse<T>` → `ApiResult<T>`.
- **Errors:** non-2xx bodies use the same envelope. `ApiErrorType` comes from the HTTP status; `ApiError.code` = `data.error_code` (`validation_failed`, `invalid_credentials`, `unauthenticated`, `forbidden`, `invoice_edit_forbidden`, `not_found`, `product_not_found`, `draft_not_found`, `insufficient_stock`, `below_cost`, `below_min_price`, `price_missing`, `customer_required`, `invoice_empty`, `account_disabled`, `return_window_closed`, `too_many_requests`, `service_busy`, `server_error`); `fieldErrors` = `data.errors`. `401 invalid_credentials` on login is wrong credentials, not session expiry. Never log bodies.
- **retry():** only on timeouts / connection errors / 5xx, and **only for idempotent requests (GET)**. Never auto-retry POST / PUT / PATCH / DELETE: the backend has no `Idempotency-Key` support, so a retry can create a duplicate invoice, payment or return. Never retry 4xx.
- **Auth token:** saved by the auth repo / session service into `flutter_secure_storage`, not by the cubit. Never log tokens, passwords or full request bodies.
- **States:** freezed sealed, concrete types, no generic `<T>`. Every screen state covers initial / loading / success / empty / failure.
- Never decide success by comparing server message strings; use status codes / fields.
- **Navigation:** all routes in `router.dart`, names from `routes.dart`, `context.goNamed / pushNamed`; auth + role redirect in GoRouter `redirect`.
- **Hive cache:** product catalog, category tree and exchange rate are cached for fast search and offline viewing; cache keys in `KKeys`. Never cache the auth token or any cost amount in Hive. The sale keeps only the server draft id.

Money (pure Dart, `core/logic/business/money/`):
- **The server computes and rounds every amount.** No invoice, return, payment or exchange-rate maths in `lib/` (fakes for dev/tests may compute).
- One named exception (ADR-0006): the 25% discount warning compares a new unit price with the list price, both server values, on exact integers (`core/logic/business/pricing/discount_warning.dart`). It produces no amount; the percent is shown rounded down.
- Every amount is a `MoneyPair {usd, syp}` exactly as sent. Parse JSON numbers through their decimal text into integers, **never `double`**; `Money` only parses and formats (no `+`, `*`, conversion or rounding). Exchange rate = `usdToSyp`.
- Display formatting only: USD with 2 decimals, SYP with no decimals.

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
