# API contract (Laravel)

Source of truth: the backend's Postman collection "MedicalWarehouse-Full-API"
v12 (2026-12-17, 114 requests). This file writes down the part the mobile app
uses, with the exact Laravel names. If this file and the collection differ,
the collection wins and this file is fixed. Decisions: ADR-0005 (envelope,
server money) and ADR-0006 (v12: two prices, category keys, roles, payment
status, purchases). What Laravel still has to change is listed under
"Backend follow-ups" at the end.

Contract tests feed the collection's example responses to every `RepoImpl`
as JSON fixtures (`test/fixtures/api/`, written by
`tool/extract_api_fixtures.dart`; example tokens replaced by `test-token`).

## Conventions

- Base URL: `API_BASE_URL` from `--dart-define`, including the version prefix
  (local example: `http://127.0.0.1:8000/api/v1`).
- Auth: Sanctum token, `Authorization: Bearer <token>`. `Accept:
  application/json` on every request.
- Keys are snake_case. Dart models use `fieldRename: FieldRename.snake`, so a
  Dart name is the camelCase of the key (`product_code` → `productCode`).
- Enums are sent as plain strings, with a sibling `*_label` in Arabic for
  display (`status` + `status_label`, `price_tier` + `price_tier_label`, …).
  The app branches on the value and shows the label.
- Dates: ISO 8601 with offset (`2026-12-17T21:57:03+00:00`); due dates and
  purchase dates are `YYYY-MM-DD`.
- Ids are integers.
- Paged lists take `per_page` and `page`.

### Envelope

Every response, success or error, has exactly four keys:

```json
{ "success": true, "code": 200, "message": "تم جلب البيانات بنجاح.", "data": {} }
```

- `code` is the real HTTP status (never 200 for an error).
- `message` is Arabic text for the user. On 500 it is always generic.
- `data` on success: an object, a list, a page (below) or `null` (logout,
  delete).
- `data` on error: `{ "error_code": "...", "errors": { "field": ["..."] } }`
  (`errors` only for field problems) or `null`.

Dart: `BaseResponse<T> { bool success; int code; String message; T? data }`
with `genericArgumentFactories`.

### Page

```json
{ "items": [ ... ], "pagination": { "current_page": 1, "last_page": 1, "per_page": 15, "total": 2 } }
```

Dart: `PageData<T> { List<T> items; Pagination pagination }`,
`Pagination { currentPage, lastPage, perPage, total }`.

### MoneyPair

Every amount is sent in both currencies:

```json
{ "usd": 57.8556, "syp": 7710 }
```

- The server computes and rounds both values. The app never converts,
  adds, multiplies or rounds them.
- Product prices in SYP come rounded to the nearest 10 (`230`, `190`).
  Invoice and payment amounts may still have USD with 4 decimals
  (`57.8556`; follow-up 9).
- Values are JSON numbers. The app parses each through its decimal text into
  an integer, never through `double`.
- Display only: USD with 2 decimals (`$57.86`), SYP with no decimals
  (`7,710 ل.س`). This is formatting, not rounding of the value.
- One comparison is allowed (ADR-0006): the 25% discount warning compares
  the new unit price with the list price, both server values, on exact
  integers. It never produces an amount.
- Dart: `MoneyPair { MoneyValue usd; MoneyValue syp }`.

## Roles in the app

The server sends only `role`. The app derives what to show from it in one
place (`core/logic/business/permissions/`); the server stays the authority.

| | Worker | Admin |
| --- | --- | --- |
| Catalog, product details, scan, photo | yes | yes |
| Sell: draft, add, quantity, invoice tier, finalize full / debt | yes | yes |
| Edit a line price in a draft (25% warning) | no | yes |
| Cancel a draft | no (follow-up 1) | yes |
| Cancel a final invoice | no | no (dashboard only, follow-up 6) |
| Edit a final invoice | no | no (`invoice_edit_forbidden`) |
| Invoices | own only | all |
| Returns (tap items, reissue) | no | yes |
| "تسديد دين" (`POST /invoices/{id}/payments`) | no | yes |
| Payment status (paid / debt) | no | yes |
| Customers: list, add | yes | yes |
| Customers: edit, delete, account | no | yes |
| Add product | no | yes |
| Purchases | no | yes |
| Cost price | never shown | never shown (entered only: add product, purchase lines) |

`super_admin` uses the dashboard: after login the app revokes the token and
shows "هذا الحساب مخصص للوحة التحكم".

## Errors

`ApiErrorType` comes from the HTTP status; `ApiError.code` is
`data.error_code`; `ApiError.fieldErrors` is `data.errors`; `ApiError.message`
is `message`. Bodies are never logged.

| Status | `error_code` | When | App |
| --- | --- | --- | --- |
| 401 | `invalid_credentials` | Wrong email/password on `POST /auth/login` | Login form error; **not** a session expiry |
| 401 | `unauthenticated` | Missing, expired or revoked token | Clear the session, go to login |
| 403 | `forbidden` | Role not allowed | Message; specific texts below |
| 403 | `invoice_edit_forbidden` | Editing a final invoice (super admin only) | "لا يمكن تعديل فاتورة نهائية" |
| 404 | `not_found` | Missing record or route (message names it) | Not-found state |
| 404 | `product_not_found` | Unknown product id, barcode or code; unknown purchase line barcode (`errors["items.N.barcode"]`) | "Search by name" offer on scan; line error on a purchase |
| 404 | `draft_not_found` | Unknown draft, or the invoice is no longer a draft | Drop the stored draft id, start over |
| 422 | `validation_failed` | Any FormRequest failure; `errors` per field | Field errors in forms; otherwise the message |
| 422 | `insufficient_stock` | Quantity above stock; key `quantity` or `items.{i}.quantity` | Line error |
| 422 | `below_cost` | Price under cost (only super admin may); message has no figure | Line error |
| 422 | `customer_required` | Debt without a customer | Ask for a customer |
| 422 | `return_window_closed` | Return after `returns.window_days` | Message |
| 429 | `too_many_requests` | Throttling (login 5/min); `Retry-After` header | Message with wait |
| 503 | `service_busy` | Image recognition (Gemini) down | Retry later; barcode still works |
| 500 | `server_error` | Anything unexpected | Generic error + retry |

A worker never sees the actions Laravel forbids them (roles table above). If
a `403` still arrives, the app shows:

| Action | Text |
| --- | --- |
| Worker opens another worker's invoice (`GET /invoices/{id}`, `/invoices/number/{n}`) | "هذه الفاتورة لبائع آخر" |
| Any other `403 forbidden` | the server's `message` |

Retry: GET only, on timeout / connection / 5xx. Never POST, PUT, PATCH or
DELETE (no `Idempotency-Key` support).

## Shared objects

### User

```json
{ "id": 3, "name": "سامر (وركر)", "email": "field@example.com", "phone": "0933000003",
  "role": "worker", "role_label": "وركر (بائع)", "is_active": true }
```

`role`: `super_admin | admin | worker`.

### Category

Inside a product:

```json
{ "id": 8, "key": null, "name": "حليب أطفال وأغذية",
  "parent": { "id": 7, "key": null, "name": "مستحضرات أطفال" } }
```

- The six main categories have a fixed `key`: `human | labs | dental |
  pharmacists | braces | medical_devices`. A main category created later
  may have `key: null` (follow-up 7).
- Subcategories have `key: null`; their main key is `parent.key`.
- Target (not in v12): `first_price_label` and `second_price_label`, nullable
  strings on a category, on its `parent` and on every node of the category
  tree (follow-up 12). The app reads them when they are there.
- `parent` is `null` for a main category.
- Main key of a product: `category.key ?? category.parent?.key`.

### Price labels

One function, `priceLabelsFor`, names each of the two prices with the first
of these that is there:

1. the category's own `first_price_label` / `second_price_label` (target);
2. its parent's;
3. the built-in table by main key, `KPriceLabels`:

| Main key | `first` | `second` |
| --- | --- | --- |
| `human` | طبيب | عموم |
| `dental` | طبيب | طالب |
| `labs` | طبيب | عموم |
| `pharmacists` | صيدلي | عموم |
| `braces` | صيدلي | عموم |
| `medical_devices` | صيدلي | عموم |
| `null` or unknown | سعر 1 | سعر 2 |

- A name from the server shows exactly as sent. A blank one counts as
  missing, and so do "السعر الأول" / "السعر الثاني".
- The app never shows "السعر الأول" / "السعر الثاني" (Saleh, 2026-12-18).
  `first` / `second` are API values only. "سعر 1" / "سعر 2" is the last
  resort for a product whose main key is `null` or unknown.
- Product cards, product details, catalog filters and every sale line use
  these names. The server's `*_tier_label` texts are parsed, never shown.
- Invoice lines are named from `items[].category_key` (target contract
  below). v12 does not send it: the app fills it from the cached product
  with the same id, else "سعر 1" / "سعر 2". A name from the server also
  comes from that cached product, because lines do not carry it. Search results carry no
  category yet (follow-up 8).

### Product

```json
{ "id": 4, "name": "أموكسيسيلين 500 ملغ (16 كبسولة)", "product_code": "MED-004",
  "manufacturer": "Asia Pharma", "barcode": "6291000000134",
  "description": "مضاد حيوي واسع الطيف",
  "image_url": "http://127.0.0.1:8000/images/products/med-004.jpg",
  "category": { "id": 1, "key": "human", "name": "بشري", "parent": null },
  "prices": { "first": {"usd":1.75,"syp":230}, "second": {"usd":1.4,"syp":190} },
  "stock_quantity": 190, "min_stock_alert": 30, "is_low_stock": false,
  "is_active": true, "created_at": "2026-12-17T21:57:03+00:00" }
```

- `barcode`, `description`, `image_url`, `manufacturer` may be `null`.
- Target: `images: [{id, url, sort_order, is_primary}]` (follow-up 13). With
  two or more the details page shows a gallery; without the key the app uses
  `image_url`.
- `prices.cost` is sent to super admins. The app's `ProductPricesModel`
  has no cost field, so it is never read, shown or cached, for any role.
- Inactive products (`is_active: false`) are hidden from the catalog and the
  sale.
- Adding items to a draft lowers `stock_quantity` at once.

### Search result

`GET /products/search` returns a plain list (no page) of:

```json
{ "id": 20, "name": "جهاز قياس سكر + 10 شرائح", "product_code": "DEV-002",
  "manufacturer": "Accu-Chek", "barcode": "6291000000264",
  "image_url": "http://127.0.0.1:8000/images/products/dev-002.jpg",
  "price": { "tier": "first", "tier_label": "السعر الأول", "usd": 19.5, "syp": 2590 },
  "stock_quantity": 19, "is_low_stock": false, "is_active": true }
```

One price, for the tier asked with `price_tier` (default `first`). No
category (follow-up 8).

### Customer

```json
{ "id": 11, "name": "د. ياسر عبد الله", "shop_name": "صيدلية الحياة",
  "price_tier": "second", "price_tier_label": "السعر الثاني", "phone": "0944999888",
  "address": "دمشق - المالكي", "notes": null, "created_at": "2026-12-17T21:57:11+00:00" }
```

- `price_tier`: `first | second`, required by v12. The app always sends
  `first` and never reads or shows it: customers have no type and no price
  of their own (Saleh, 2026-12-22). To be dropped (follow-up 10).
- `shop_name`, `address`, `notes` may be `null`.
- Inside an invoice the customer has only `id, name, shop_name, price_tier,
  price_tier_label, phone`.

### Invoice

```json
{ "id": 13, "invoice_number": "INV-202612-00013",
  "status": "final", "status_label": "نهائية",
  "price_tier": "second", "price_tier_label": "السعر الثاني",
  "exchange_rate": 133,
  "customer": { "id": 11, "name": "...", "shop_name": "...", "price_tier": "second", "price_tier_label": "السعر الثاني", "phone": "..." },
  "seller": { "id": 3, "name": "سامر (وركر)" },
  "totals": { "adjusted": {"usd":57.8556,"syp":7710} },
  "payment": { "status": "paid", "paid": {"usd":57.8556,"syp":7710}, "due": {"usd":0,"syp":0},
               "summary": "دفع 57.86 من 57.86 $ (7710 من 7710 ل.س)", "due_date": null, "is_overdue": false },
  "returns": { "window_days": 30, "deadline": "2027-01-16T23:59:59+00:00", "is_window_open": true,
               "returned": {"usd":0,"syp":0} },
  "reissue": { "reason": null, "reason_label": null, "replaces": null, "replaced_by": null },
  "notes": "تسليم بكرا",
  "items": [ { "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
               "quantity": 2, "returned_quantity": 0, "returnable_quantity": 2,
               "adjusted_unit_price": {"usd":1.1278,"syp":150},
               "adjusted_line_total": {"usd":2.2556,"syp":300} } ],
  "payments": [ { "payment_id": 8, "amount": {"usd":57.8556,"syp":7710}, "currency": "syp",
                  "original_amount": 7710, "method": "cash",
                  "paid_at": "2026-12-17T21:57:13+00:00", "is_voided": false } ],
  "finalized_at": "2026-12-17T21:57:13+00:00", "created_at": "2026-12-17T21:57:12+00:00" }
```

- `status`: `draft | final | cancelled | replaced`.
- `price_tier`: `first | second`, per invoice (v12). The app shows it as one
  switch above the lines. **Target:** each item has its own `price_tier`
  (see "Target: line prices"); then the app ignores the invoice's value and
  hides that switch.
- `customer` is `null` for a walk-in sale.
- Admins and workers get only `totals.adjusted` and the `adjusted_*` line
  amounts. `totals.real`, `real_unit_price` and `real_line_total` are sent
  to super admins only; the app parses them as optional and never shows
  them (no "قبل الخصم").
- `payment.status`: `unpaid | partial | paid` ("غير مدفوعة" / "مدفوعة
  جزئياً" / "مدفوعة"). An unknown value shows `payment.summary`.
- `payments[].method` and every `method` the app sends: `cash` (default,
  "نقدي") | `card` ("بطاقة") | `bank_transfer` ("تحويل بنكي").
- `reissue.reason`: `return | settlement`. An unknown value shows
  `reason_label`. `replaces` and `replaced_by` are `{id, invoice_number}` or
  `null`.
- `returns.deadline` is `null` and `is_window_open` `false` on a draft.
- List items (`GET /invoices`) have the same keys **without** `items` and
  `payments`.

### Return

```json
{ "id": 2, "return_number": "RET-202612-00002",
  "invoice": { "id": 14, "invoice_number": "INV-202612-00014" },
  "customer": { "id": 2, "name": "د. منى حداد" },
  "processed_by": { "id": 2, "name": "ريم (الريسبشن)" },
  "total": {"usd":3,"syp":400},
  "settlement": { "debt_reduced": {"usd":0,"syp":0}, "store_credit": {"usd":0,"syp":0},
                  "refund": { "usd": 0, "currency": null, "amount": null, "method": null } },
  "deferred": true, "reissued_invoice_id": null, "reason": null, "window_overridden": false,
  "returned_at": "2026-12-17T21:57:13+00:00",
  "items": [ { "invoice_item_id": 37, "product_id": 9, "product_name": "...", "quantity": 1,
               "restocked": true, "unit_price": {"usd":3,"syp":400}, "line_total": {"usd":3,"syp":400} } ] }
```

`settlement.refund` is **not** a MoneyPair: it is its own type
`RefundModel {usd, currency, amount, method}`. `deferred: true` = tapped,
waiting for reissue.

### Payment

```json
{ "id": 10, "currency": "usd", "amount": 5, "value": {"usd":5,"syp":665},
  "exchange_rate": 133, "method": "cash", "note": null,
  "paid_at": "2026-12-17T21:57:14+00:00", "is_voided": false, "voided_at": null, "void_reason": null,
  "allocations": [ { "invoice_id": 16, "invoice_number": "INV-202612-00016", "amount_usd": 5 } ] }
```

`amount` is in `currency`; `value` is the server's pair.

### Purchase

```json
{ "id": 1, "purchase_number": "PUR-202612-00001",
  "status": "final", "status_label": "مُدخلة للمستودع",
  "supplier_name": "شركة الأمل للتجهيزات الطبية", "supplier_invoice_number": "A-7781",
  "purchased_at": "2026-12-17", "currency": "usd", "exchange_rate": 133,
  "items_count": 2, "total_quantity": 110,
  "total": {"usd":160,"syp":21000},
  "notes": "بضاعة الشهر", "user": { "id": 2, "name": "ريم (الريسبشن)" },
  "cancelled_by": null, "cancelled_at": null,
  "items": [ { "id": 1, "product_id": 1, "product_name": "بانادول 500 ملغ (24 مضغوطة)",
               "product_code": "MED-001", "barcode": "6291000000103",
               "quantity": 100, "stock_quantity_now": 318,
               "unit_cost": {"usd":0.55,"syp":70}, "line_total": {"usd":55,"syp":7000} } ],
  "created_at": "2026-12-17T21:57:10+00:00" }
```

- `status`: `final | cancelled`. Cancelling is super admin only (not in
  the app).
- `total`, `unit_cost` and `line_total` are cost amounts. Laravel sends
  them to admins (follow-up 2); the app parses them as optional and **never
  shows them**.
- List items have the same keys without `items`.

## Endpoints

### Auth

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| POST | `/auth/login` | `{email, password}` | `{token, token_type: "Bearer", user: User}` |
| GET | `/auth/me` | | `User` |
| POST | `/auth/logout` | | `null` |

- Login with `role = super_admin`: the app calls `POST /auth/logout` with
  the new token, stores nothing, and shows "هذا الحساب مخصص للوحة التحكم".
- `401 invalid_credentials` and `429 too_many_requests` are login errors.

### Exchange rate

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/exchange-rates/current` | `{usd_to_syp: 133, currency: "SYP"}` |

Shown for information only; the app never converts with it. Setting the rate
is dashboard-only. Changing it reprices open drafts on the server.

### Categories

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/categories?tree=1` | `[ {id, key, name, type: "category", parent_id: null, description, sort_order, is_active, products_count, subcategories: [ {id, key: null, name, type: "subcategory", parent_id, …} ], created_at} ]` |

The catalog filter is two levels: main category (by `key`), then
subcategory.

### Products

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/products?search=&category_id=&category_key=&manufacturer=&low_stock=0\|1&per_page=&page=` | `PageData<Product>` |
| GET | `/products/search?q=&limit=&category_id=&category_key=&price_tier=` | `[SearchResult]` |
| GET | `/products/{id}` | `Product` |
| GET | `/products/barcode/{code}` | `Product` (404 `product_not_found`) |
| POST | `/products` (multipart, admin) | `Product` (201) |
| POST | `/products/identify` (multipart) | `Identification` |

- `search` matches name, product_code, barcode and manufacturer.
  `category_id` of a main category includes its subcategories.
  `category_key` filters by main category.
- `/products/search` is the type-ahead: `q` is required (`422` without),
  Arabic-aware (prefix, article, taa marbuta), exact barcode and product
  code. The app calls it online with a 300 ms debounce, drops answers to
  older queries, and searches the cached catalog offline. The sale sends
  the `price_tier` a new line would get (the invoice's on v12, `first` with
  line prices), the others `first`; the catalog draws each card from the
  cached product with the same id when it has one.
- `/products/barcode/{code}` accepts a barcode or a product_code. The app
  URL-encodes `code` as one path segment.
- Manufacturer filter options are built from the cached catalog.
- `GET /products` rows are decoded one by one. A row the app cannot read is
  left out, counted in a notice ("تعذّر عرض N منتجات"), and logged in debug
  builds by position and field (`GET /products items[2].prices.first:
  missing`), never by value. When no row of a page can be read, the page is an
  error.
- Inactive rows are hidden, so a page can have nothing to show: the app goes
  on to the next page while there is one.

`POST /products` (admin; worker `403`), `multipart/form-data`:

| Field | |
| --- | --- |
| `name` | required |
| `category_id` | required (main or subcategory) |
| `price_currency` | `usd \| syp`; prices sent in SYP are converted by the server |
| `cost_price`, `first_price`, `second_price` | required |
| `product_code` | optional (server makes `P-00027` style when empty) |
| `manufacturer`, `barcode`, `description` | optional |
| `initial_stock`, `min_stock_alert` | optional integers |
| `image` | optional file (v12: one photo) |
| `images[]` | **target**: up to 6 files, the main one first (follow-up 13) |

`422 validation_failed` with field errors (duplicate `product_code`,
missing prices). The app shows `cost_price` only while it is typed; after
saving it is never shown.

In the app (admin, `/products/new`, "إضافة منتج" on the catalog): name,
category (main, then an optional subcategory), price currency, cost, the two
sale prices named by the main category ("سعر الطبيب" / "سعر الطالب"…, shown
only once a category is chosen), then optional code, barcode, manufacturer,
initial stock, low-stock alert and description (both counts start empty;
empty is not sent, so the server default applies). Checked locally first
(`ProductDraft`), sent once (never retried), and `422` field errors show
under their fields. Up to 6 optional photos (camera or photos,
`image_picker`, ADR-0007), scaled to at most 1600 px, JPEG quality 85. Until
the server takes `images[]` only the first is sent, as the multipart file
`image`; without one no `image` part is sent. The saved
product opens on its page and joins the device cache.

`POST /products/identify`, multipart: `image` (file) or `barcode` (text).

```json
{ "found": true, "method": "barcode", "confidence": 1, "barcode_read": "6291000000103",
  "reason": null,
  "product": { …Product without category… },
  "candidates": [],
  "matches": [ { "rank": 1, "product_id": 1, "name": "...", "product_code": "MED-001",
                 "manufacturer": "GSK", "barcode": "6291000000103", "confidence": 1,
                 "stock_quantity": 318, "prices": { "first": {…}, "second": {…} }, "image_url": "..." } ] }
```

- `method`: `barcode | image`. `confidence` is 0..1.
- The app lists `matches` (ranked) only and the user confirms one; it
  never adds a product automatically. No match: "لم نتعرّف على المنتج" with
  a "بحث بالاسم" action.
- `503 service_busy`: recognition is down; barcode scanning still works.
- `422 validation_failed` when neither `image` nor `barcode` is sent.

### Customers

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| GET | `/customers?search=&price_tier=&per_page=&page=` | | `PageData<Customer>` |
| GET | `/customers/{id}` | | `Customer` |
| POST | `/customers` | `{name, price_tier, shop_name?, phone, address?, notes?}` | `Customer` (201) |
| PUT | `/customers/{id}` (admin) | same as POST | `Customer` |
| DELETE | `/customers/{id}` (admin) | | `null` |
| GET | `/customers/{id}/account` (admin) | | account |

- The app always sends `price_tier: "first"` and never filters by it.
- `search` matches name, shop_name and phone; `price_tier` filters.
- `price_tier` outside `first | second`: `422` "فئة السعر لازم تكون: first
  أو second."
- Account: `{customer, invoiced, paid, outstanding_debt, overdue_debt,
  credit, net_balance, open_invoices_count, open_invoices: [{id,
  invoice_number, finalized_at, due_date, is_overdue, payment_status, total,
  paid, due}]}` (amounts are MoneyPairs), from the admin's customer details
  ("عرض حساب الزبون").

### Sale (server draft)

| Step | Method | Path | Body |
| --- | --- | --- | --- |
| Open | POST | `/invoices/draft` | `{customer_id?, price_tier?, notes?}` |
| Add item | POST | `/invoices/{id}/items` | `{product_id, quantity}` or `{barcode, quantity}` |
| Change quantity | PATCH | `/invoices/{id}/items/{item_id}` | `{quantity}` |
| Remove item | DELETE | `/invoices/{id}/items/{item_id}` (not in the collection; to confirm) | |
| Change tier / customer / notes | PATCH | `/invoices/{id}` | `{price_tier?, customer_id?, notes?}` |
| Switch a line's price (target) | PATCH | `/invoices/{id}/items/{item_id}` | `{price_tier}` |
| Edit prices (admin) | PUT | `/invoices/{id}/prices` | `{currency: "usd"\|"syp", items: [{id, adjusted_unit_price}]}` (per unit, in `currency`) |
| Finalize | POST | `/invoices/{id}/finalize` | `{payment_mode: "full"\|"debt", payment_currency, payment_method, due_date?}` |
| Cancel (admin, draft only) | POST | `/invoices/{id}/cancel` | |

- Every step returns the whole `Invoice`; the sale screen renders it as is.
- **Price (v12).** The seller chooses it by hand. A draft opens with
  `price_tier: "first"`; one switch above the lines sends `PATCH
  /invoices/{id} {price_tier}`. Its two sides carry the names of the lines'
  categories ("طبيب / صيدلي" | "عموم / طالب" on a mixed sale). Laravel
  re-prices the lines still on their list price; prices edited by hand stay.
- **Price (target).** When every line carries a `price_tier`, that switch is
  hidden and each line has its own (`PATCH /invoices/{id}/items/{item_id}
  {price_tier}`).
- **Customer.** `PATCH /invoices/{id}` always sends the invoice's current
  `price_tier` with `customer_id`, so a customer change never moves a price.
- **Finalize.** The app offers only "مدفوعة" (`full`) and "دين" (`debt`,
  needs a customer: `customer_required`). It never sends `partial` or
  `paid_amount` (follow-up 3). A debt is paid later with "تسديد دين".
- **25% warning** (admin, app only, nothing logged): when a new unit price
  is more than 25% below the line's list price for the line's tier, a
  dialog "خصم كبير" / "السعر الجديد أقل من سعر {label} بـ {n}%." with
  "تأكيد السعر" / "تعديل". It never blocks. The list price comes from the
  cached catalog, else `GET /products/{id}`; if neither answers, no warning.
- Errors: `insufficient_stock` (key `quantity`), `below_cost`,
  `draft_not_found`, `customer_required`, `invoice_edit_forbidden`.
- The device stores only the draft id (Hive, per user). Offline: the sale is
  read-only.
- Cancel is shown to admins on a draft only, never on a final invoice.
- `POST /invoices` (whole invoice in one request) exists; the app uses the
  draft flow only.

### Invoices

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/invoices?status=&customer_name=&search=&date_from=&date_to=&per_page=&page=` | `PageData<Invoice>` (no items / payments), newest first |
| GET | `/invoices/{id}` | `Invoice` |
| GET | `/invoices/number/{invoice_number}` | `Invoice` (404 `not_found`) |

- Workers get only their own invoices (any `seller_id` is ignored). Admins
  get all.
- `customer_name` matches customer name and shop name; `search` also matches
  the invoice number.
- A worker opening another worker's invoice gets `403 forbidden`: the app
  shows "هذه الفاتورة لبائع آخر".
- `date_from` / `date_to` (`YYYY-MM-DD`) are an optional range filter.

### Payment status (admin)

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| PATCH | `/invoices/{id}/payment-status` | `{payment_status: "paid", currency, method, note?}` or `{payment_status: "unpaid", reason?}` | `Invoice` |

- `paid` records one payment for everything still due, in `currency`
  (`usd | syp`) with `method` (`cash | card | bank_transfer`).
- `unpaid` voids the payments recorded on this invoice only, so it is a full
  debt again.
- `422 validation_failed`: already paid ("الفاتورة مدفوعة بالكامل أصلاً."),
  or a payment is shared with other invoices or left credit (only super admin
  can void it). The app shows the server's message as is.
- Worker `403`. Final invoices only.
- On invoice details (admin): "حالة الدفع" opens `/invoices/{id}/payment-status`
  in the app: "مدفوعة" (currency + method + optional note, confirm dialog
  with the exact due amount) or "دين" (reason optional, confirm dialog with
  the exact paid amount). Only the changes the invoice allows are offered:
  "مدفوعة" while `payment.due` is not zero, "دين" while `payment.paid` is not
  zero **and the invoice has a customer**. Never retried automatically.
- A walk-in invoice (`customer: null`) can never become a debt: nobody can be
  asked to pay it, and a final invoice cannot get a customer. The app shows
  "دين" disabled with "لا يمكن تحويل فاتورة بلا زبون إلى دين." and sends
  nothing. Target: `422 customer_required` (Backend follow-up 11); v12 does
  not check it.

### Returns (admin)

| Step | Method | Path | Body | `data` |
| --- | --- | --- | --- | --- |
| Tap an item | POST | `/invoices/{id}/items/{item_id}/return` | `{quantity?}` (default: all remaining; `restock` defaults to true) | `{return: Return, invoice: Invoice}` |
| Reissue | POST | `/invoices/{id}/reissue` | `{settlement: "store_credit"\|"refund", refund_currency?, refund_method?, reason?}` | new `Invoice` (201) |
| Returns of an invoice | GET | `/invoices/{id}/returns` | | `[Return]` |

- After reissue the old invoice is `replaced` (`reissue.replaced_by`) and the
  app opens the new one (`reissue.replaces` points back).
- Reissuing a replaced invoice: `422 validation_failed` (key `invoice`).
- Settlement order: the server reduces the debt first, then gives store
  credit or a refund. After reissue the app shows the settlement from
  `GET /invoices/{old_id}/returns`.

### Debts (admin)

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| POST | `/invoices/{id}/payments` | `{amount, currency, method}` | `Payment` (201) |

- "تسديد دين" uses `POST /invoices/{id}/payments`; the invoice keeps its
  number. Admin only (a worker gets `403`); methods `cash | card |
  bank_transfer`. A debt can be paid in several payments; after the first one the
  status is "مدفوعة جزئياً".
- Paying more than due: `422 validation_failed` (key `amount`); the app
  shows the server's message under the amount field.
- Shown to admins on a final invoice whose `payment.due.usd` is not zero.
  "كامل المتبقي" sends `payment.due[currency]` exactly as the server sent
  it. After a payment the app reads `GET /invoices/{id}` again and prints a
  payment receipt.
- `POST /invoices/{id}/settle` is not used.

### Purchases (admin)

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| POST | `/purchases` | below | `Purchase` (201) |
| GET | `/purchases?search=&supplier=&status=&product_id=&user_id=&date_from=&date_to=&per_page=&page=` | | `PageData<Purchase>` (no items), newest first |
| GET | `/purchases/{id}` | | `Purchase` |

```json
{ "supplier_name": "شركة الأمل للتجهيزات الطبية", "supplier_invoice_number": "A-7781",
  "purchased_at": "2026-12-17", "currency": "usd", "update_cost_price": true, "notes": "بضاعة الشهر",
  "items": [ { "product_id": 1, "quantity": 100, "unit_cost": 0.55 },
             { "barcode": "6291000000356", "quantity": 10, "unit_cost": 10.5,
               "first_price": 16, "second_price": 14.5 } ] }
```

- `GET /purchases` answering `404` means the deploy is older than v12: the list
  says "فواتير الشراء غير متاحة على الخادم حالياً" with a retry.
- Each line has `product_id` or `barcode`, `quantity` and `unit_cost`
  (required, in `currency`); `first_price` / `second_price` are optional new
  selling prices.
- `supplier_invoice_number`, `purchased_at` (default today) and `notes` are
  optional. `update_cost_price` defaults to `true` in the app.
- `search` matches purchase number, supplier and supplier invoice number;
  `date_from` / `date_to` filter `purchased_at`.
- Errors: `422` no items ("ضيف منتج واحد على الأقل لفاتورة الشراء."), `422`
  missing `items.N.unit_cost`, `404 product_not_found` with
  `errors["items.N.barcode"]` ("لا يوجد منتج بهذا الباركود. ضيف المنتج
  أولاً."), worker `403`.
- The app never shows `unit_cost`, `line_total` or `total` after entry.
- The app does not parse `unit_cost`, `line_total` or `total` at all
  (`PurchaseModel` has no such fields), so no cost reaches a widget or the
  cache. The list shows supplier, number, date, status, line count and
  total quantity; the details show each line's product, quantity and
  `stock_after` ("المخزون الآن").
- New purchase (admin, `/purchases/new`): lines come from `/products/search`
  (sent as `product_id`) or, for a code the search does not know, by
  `barcode`. The app checks locally first (supplier, at least one line,
  whole quantity from 1, unit cost above zero, optional prices above zero)
  and sends `POST /purchases` once; it is never retried. Server field
  errors (`items.N.unit_cost`, `items.N.barcode`…) show on their line. After
  saving, the app opens the purchase, which shows no cost.

## Target: line prices (not in v12 yet)

Saleh, 2026-12-22 (replaces the customer type of 2026-12-18). The app
supports both servers: v12 (one `price_tier` for the invoice) and this one.
It decides from the answer: when every line has a `price_tier`, the prices
are per line.

**Invoice items** — each line has its own price:

```json
{ "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
  "quantity": 2, "price_tier": "first", "category_key": "pharmacists",
  "adjusted_unit_price": {"usd":1.1278,"syp":150},
  "adjusted_line_total": {"usd":2.2556,"syp":300} }
```

- `items[].price_tier`: `first | second`, the price the line is sold at. A
  new line is always `first`, whoever the customer is.
- `items[].category_key`: the product's main key (`category.key ??
  category.parent.key`), which names the two prices (table above).

**Switch one line** — `PATCH /invoices/{id}/items/{item_id}
{price_tier: "first" | "second"}` (draft only, any seller). Answers the whole
`Invoice`. The line takes the list price of the new tier; a hand-edited
price is dropped. `404 not_found` for an unknown item. The same route still
takes `{quantity}`.

**Customer change** — `PATCH /invoices/{id} {customer_id}` never changes a
line's tier or price.

## Not used by the app

Dashboard-only in the collection: set exchange rate and its history,
category create/update/delete, product update/delete, stock adjustments
and movements, purchase cancel, `POST /invoices` (one request), editing a
final invoice, cancelling a final invoice, returns list,
`/invoices/{id}/settle`, customer payments / pay on account / apply credit,
debts list, payments list and void, reports, users.

## Backend follow-ups

What Laravel should change. The app handles today's behaviour; each item
says what the app does until then.

1. **HIGH.** The seller can't cancel their own draft (worker `403`) and
   drafts never expire, so stock stays reserved. Needed: the seller cancels
   their own draft; auto-cancel after `DRAFT_TTL_MINUTES` with stock
   released; `expires_at` on drafts; `draft_not_found` with "انتهت مدة
   الفاتورة المسودة، افتح فاتورة جديدة."; `GET /invoices?status=draft` for
   the seller's own drafts. When it ships, the app adds "إلغاء الفاتورة" for
   the worker on their own drafts, an "مسودات مفتوحة" list, and the expiry
   message.
2. Purchases return `unit_cost`, `line_total` and `total` to admin: they
   should be super_admin only. The app hides them.
3. Finalize still accepts `payment_mode: partial`: it should accept `full |
   debt` only. The app never sends `partial`.
4. After a super-admin edit, the paid SYP changed 7710 → 7716.55 (due
   373.45): keep the SYP actually paid; no SYP decimals.
5. Product 15: usd 5 / syp 665, not rounded to the nearest 10.
6. Admin can cancel a final invoice: it should be super_admin only. The app
   shows cancel on drafts only.
7. Main categories can still be created (`key: null`): they should be fixed
   to the six keys. The app shows the generic price names for them.
8. Add the main category key to invoice items and `/products/search`
   results, so lines can be labelled without the cache.
9. USD amounts still have 4 decimals (low priority). The app shows 2.
10. **HIGH (target contract, not in v12 yet).** Prices per line, as in
    "Target: line prices":
    - `items[].price_tier` (`first | second`) + `items[].category_key`; a new
      line is always `first`.
    - `PATCH /invoices/{id}/items/{item} {price_tier}` switches one line.
    - Changing the draft's customer never re-prices.
    - Then drop the invoice-level `price_tier` and `customer.price_tier`
      (until then keep accepting them: the app sends both).
    Until then the app switches the whole invoice with `PATCH
    /invoices/{id} {price_tier}` and names lines from the cached product.
11. `PATCH /invoices/{id}/payment-status` with `{payment_status: "unpaid"}`
    should answer `422 customer_required` when the invoice has no customer
    (walk-in): nobody can be asked to pay that debt, and a final invoice
    cannot get a customer. The app already never offers it (the fake answers
    `customer_required`).
12. **Target (not in v12 yet).** `first_price_label` and
    `second_price_label` on every category object: inside a product, on its
    `parent`, and in the category tree. `null` when the dashboard has not
    named the prices; the app then uses its built-in names.
13. **Target (not in v12 yet).** Up to 6 photos per product: `images[]` on
    `POST /products` (the main one first), and `images: [{id, url,
    sort_order, is_primary}]` on the product, with `image_url` the main one.
    The app already reads `images`; it sends only the first photo until this
    ships.

Also noted, not asked yet:

- The `return_window_closed` example in the error reference answers
  `validation_failed` (a replaced invoice), so the code has no example.
- The shared-payment `422` on `PATCH /invoices/{id}/payment-status` sends
  `validation_failed`, so the app can only show the message.
- `DELETE /invoices/{id}/items/{item_id}` is not in the collection; the app
  uses it to remove a line. Confirm it.
- `PATCH /invoices/{id}` should accept `{customer_id: null}` to take the
  customer off a draft.
- `Idempotency-Key` on money POSTs (finalize, payments, payment status,
  returns, reissue, purchases). Until then the app never retries POST / PUT /
  PATCH / DELETE.
