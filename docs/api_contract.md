# API contract (Laravel)

Source of truth: the backend's Postman collection "MedicalWarehouse-Full-API"
v14 (2026-12-24, 159 requests). This file writes down the part the mobile app
uses, with the exact Laravel names. If this file and the collection differ,
the collection wins and this file is fixed. The v15 parts (product units,
stock changes) come from the backend's change notes in the dashboard repo
(`docs/api_changes_backend.md`); no v15 collection has been shared yet. Decisions: ADR-0005 (envelope,
server money), ADR-0006 (two prices, category keys, roles, payment status,
purchases) and ADR-0008 (v14: a price per line, missing prices, max discount,
draft expiry, scan). A part marked "app: PR NN" is live on the server and
reaches the screens in that PR. What Laravel still has to change is listed under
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
{ "usd": 9.26, "syp": 1220 }
```

- The server computes and rounds both values. The app never converts,
  adds, multiplies or rounds them.
- USD always has 2 decimals. SYP is rounded to the nearest 10, **except**
  the price of a product priced in SYP (`price_currency: "syp"`): it stays
  exactly as typed (`186`), and its `min_prices` may have decimals
  (`1309.5`). A payment in SYP is stored exactly.
- Values are JSON numbers. The app parses each through its decimal text into
  an integer, never through `double`.
- Display only: USD with 2 decimals (`$9.26`), SYP with no decimals
  (`1,220 ل.س`). This is formatting, not rounding of the value.
- One comparison is allowed (ADR-0006, ADR-0008): the discount warning compares
  the new unit price with the list price, or with `min_prices` when the
  product has a maximum discount, on exact integers. It never produces an amount.
- Dart: `MoneyPair { MoneyValue usd; MoneyValue syp }`.

## Roles in the app

The server sends only `role`. The app derives what to show from it in one
place (`core/logic/business/permissions/`); the server stays the authority.

| | Worker | Admin |
| --- | --- | --- |
| Catalog, product details, scan, photo | yes | yes |
| Sell: draft, add, quantity, price of a line, finalize full / debt | yes | yes |
| Edit a line price in a draft (25% warning) | no | yes |
| Cancel a draft | own drafts (app: PR 66) | yes |
| Cancel a final invoice | no | no (super admin, dashboard only) |
| Edit a final invoice | no | no (`invoice_edit_forbidden`) |
| Invoices | own only | all |
| Returns (tap items, reissue) | no | yes |
| "تسديد دين" (`POST /invoices/{id}/payments`) | no | yes |
| Daily sales | own total | total and a row per seller |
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
| 403 | `account_disabled` | The account was deactivated | On login, at app start or on any other request: clear the session, login screen with "تم إيقاف هذا الحساب" |
| 403 | `invoice_edit_forbidden` | Editing a final invoice (super admin only) | "لا يمكن تعديل فاتورة نهائية" |
| 404 | `not_found` | Missing record or route (message names it) | Not-found state |
| 404 | `product_not_found` | Unknown product id, barcode or code; unknown purchase line barcode (`errors["items.N.barcode"]`) | "Search by name" offer on scan; line error on a purchase |
| 404 | `draft_not_found` | Unknown, cancelled or expired draft | Drop the stored draft id; "انتهت صلاحية هذه الفاتورة" with a new-invoice button (app: PR 66) |
| 405 | `method_not_allowed` | Wrong HTTP method | Message |
| 422 | `validation_failed` | Any FormRequest failure; `errors` per field | Field errors in forms; otherwise the message |
| 422 | `insufficient_stock` | Quantity above stock; key `quantity` or `items.{i}.quantity` | Line error. The app then reads the product: with no stock left it says "نفدت الكمية", else "الكمية أكثر من المتوفر الآن" |
| 422 | `below_cost` | Price under cost (only super admin may); message has no figure | Line error |
| 422 | `customer_required` | Debt without a customer | Ask for a customer |
| 422 | `price_missing` | The product has no price in this tier | Message |
| 422 | `below_min_price` | Price under the max discount (super admin exempt) | The app checks first ("تعديل" only), else the message |
| 422 | `price_tier_draft_only` | `price_tier` on a final invoice | Message |
| 422 | `invoice_empty` | Finalize a draft without lines | Message |
| 422 | `invoice_replaced`, `invoice_cancelled` | Acting on a replaced or cancelled invoice | Message |
| 422 | `invoice_has_payments` | Cancel an invoice that still has payments | Message |
| 422 | `return_window_closed` | Return after `returns.window_days` | Message |
| 422 | `return_quantity_exceeded` | Returning more than is left on the line | Message |
| 422 | `amount_exceeds_due` | Paying more than due; key `amount` | Field error |
| 422 | `already_paid` | Paying a paid invoice; key `invoice` or `payment_status` | Message |
| 422 | `too_many_images` | More than 6 photos | Message |
| 429 | `too_many_requests` | Throttling (login 5/min); `Retry-After` header | Message with wait |
| 503 | `service_busy` | Image recognition down or not configured | Retry later; barcode still works |
| 500 | `server_error` | Anything unexpected | Generic error + retry |

Dashboard-only codes the app never meets are not listed (`category_not_empty`,
`import_*`, `customer_has_debt` has its own message on delete, …).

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
  has `key: null` and its own price labels.
- Subcategories have `key: null`; their main key is `parent.key`.
- `first_price_label` and `second_price_label` are on every main category of
  the category tree; the short `category` inside a product does not carry
  them. The app reads them wherever they are sent.
- `parent` is `null` for a main category.
- Main key of a product: `category.key ?? category.parent?.key`.

### Price labels

One function, `priceLabelsFor`, names each of the two prices with the first
of these that is there:

1. the category's own `first_price_label` / `second_price_label`;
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
- Invoice lines are named from `items[].category_key`. It is `null` when the
  main category has no key: the app then uses the cached product with the
  same id, else "سعر 1" / "سعر 2". A name from the server also comes from
  that cached product, because lines do not carry it. Search results carry
  `category_key` too.

### Product

```json
{ "id": 4, "name": "أموكسيسيلين 500 ملغ (16 كبسولة)", "product_code": "MED-004",
  "manufacturer": "Asia Pharma", "barcode": "6291000000134",
  "description": "مضاد حيوي واسع الطيف",
  "image_url": "http://127.0.0.1:8000/images/products/med-004.jpg",
  "images": [ { "id": 4, "url": "http://127.0.0.1:8000/images/products/med-004.jpg",
                "sort_order": 0, "is_primary": true } ],
  "category_key": "human",
  "category": { "id": 1, "key": "human", "name": "بشري", "parent": null },
  "price_currency": "usd",
  "prices": { "first": {"usd":1.75,"syp":230}, "second": {"usd":1.4,"syp":190} },
  "missing_prices": [],
  "first_max_discount_percent": null, "second_max_discount_percent": null,
  "min_prices": { "first": null, "second": null },
  "stock_quantity": 190, "min_stock_alert": 30, "is_low_stock": false,
  "is_active": true, "created_at": "2026-12-17T21:57:03+00:00" }
```

- `barcode`, `description`, `image_url`, `manufacturer` may be `null`.
- `images`: up to 6; `image_url` is the primary one. The app shows the primary
  first, then by `sort_order`. With two or more the details page shows a gallery.
- `category_key`: the main category's key, `null` when it has none.
- `price_currency`: `usd` (SYP follows the exchange rate) or `syp` (SYP is
  fixed, USD is calculated).
- `missing_prices`: the tiers with no price yet, `["second"]`. Such a price is
  sent as **0** and cannot be sold (`price_missing`). The app shows "غير محدد",
  starts a line on the other price and never offers the missing one.
- `first_max_discount_percent`, `second_max_discount_percent`: 0 to 100,
  `null` = no limit. `min_prices`: the resulting lowest price for workers and
  admins, a MoneyPair or `null`. An admin's new line price is compared with
  it before it is sent; the shown minimum counts hidden decimals up.
- `recognition_texts` (v16): up to 5 texts printed on the box (names, numbers,
  codes), used only for photo recognition and search. Always a list, `[]`
  when there are none; a server without the field is read as `[]`. Cached
  with the product, never on an invoice or a receipt.
- `warnings[]` (v16): only in the answer to `PATCH /products/{id}`, for a
  text another active product has too: `{code: "recognition_text_shared",
  field, text, message, products_count, products[]}`. The change is saved
  anyway. The app shows each `message` as sent and never caches it. `POST
  /products` sends none.
- `prices.cost` and `cost_missing` are sent to super admins. The app's `ProductPricesModel`
  has no cost field, so it is never read, shown or cached, for any role.
- Inactive products (`is_active: false`) are hidden from the catalog and the
  sale.
- Adding items to a draft lowers `stock_quantity` at once.
  `reserved_quantity` (v17) is what open drafts hold, in the base unit; what is
  on the shelf is the two added together. The app does not read it yet. Drafts
  write no stock movement: `finalize` writes one `sale` per line.
- `GET /products` sends no `price` key; only a search result has one.
- v15, a product sold in several units: `units[]` (up to 3) = `{id, unit_id,
  name, factor, is_base, barcode, prices, min_prices, missing_prices,
  first_max_discount_percent, second_max_discount_percent, sort_order}` and
  `stock_breakdown[]` = `{name, qty}`, biggest unit first. `id` is the unit of
  this product and is what a sale or purchase line sends as
  `product_unit_id`; `unit_id` is the unit of measure (`GET /units`).
  `stock_quantity` is always in the base unit (`is_base`, `factor` 1), whose
  prices and barcode are the product's own. A product without units has
  `units: []`.
- The app writes a quantity as "2 علبة" and the stock as "4 علب و3 قطع", from
  `stock_breakdown`. "نفدت الكمية" compares base units.
- `GET /products/barcode/{code}` and `/products/identify` answer
  `matched_unit` (one of `units[]`) when a unit's own barcode was read: the
  sale uses that unit without asking.
- `first_price_label` / `second_price_label` name the prices on products,
  search results and invoice lines. The table by category key is only for an
  answer without them.

### Search result

`GET /products/search` returns a plain list (no page) of:

```json
{ "id": 20, "name": "جهاز قياس سكر + 10 شرائح", "product_code": "DEV-002",
  "manufacturer": "Accu-Chek", "barcode": "6291000000264",
  "category_key": "medical_devices",
  "image_url": "http://127.0.0.1:8000/images/products/dev-002.jpg",
  "price": { "tier": "first", "tier_label": "السعر الأول", "usd": 19.5, "syp": 2590 },
  "price_currency": "usd", "price_missing": false, "min_price": null,
  "stock_quantity": 19, "is_low_stock": false, "is_active": true }
```

One price, for the tier asked with `price_tier` (default `first`), with its
own `price_missing` and `min_price` (MoneyPair or `null`). No `category`
object, only `category_key`.

### Customer

```json
{ "id": 11, "name": "د. ياسر عبد الله", "shop_name": "صيدلية الحياة",
  "price_tier": "second", "price_tier_label": "السعر الثاني", "phone": "0944999888",
  "address": "دمشق - المالكي", "notes": null, "created_at": "2026-12-17T21:57:11+00:00" }
```

- `price_tier`: `first | second`, required by the server. The app always sends
  `first` and never reads or shows it: customers have no type and no price
  of their own (Saleh, 2026-12-22).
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
  "totals": { "adjusted": {"usd":9.26,"syp":1220} },
  "payment_status": "paid", "payment_status_label": "مدفوعة",
  "payment": { "status": "paid", "paid": {"usd":9.26,"syp":1220}, "due": {"usd":0,"syp":0},
               "summary": "دفع 9.26 من 9.26 $ (1220 من 1220 ل.س)", "due_date": null, "is_overdue": false },
  "returns": { "window_days": 30, "deadline": "2027-01-16T23:59:59+00:00", "is_window_open": true,
               "returned": {"usd":0,"syp":0} },
  "reissue": { "reason": null, "reason_label": null, "replaces": null, "replaced_by": null },
  "notes": "تسليم بكرا",
  "items": [ { "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
               "quantity": 2, "price_tier": "first", "category_key": "human",
               "returned_quantity": 0, "returnable_quantity": 2,
               "adjusted_unit_price": {"usd":1.13,"syp":150},
               "adjusted_line_total": {"usd":2.26,"syp":300} } ],
  "payments": [ { "payment_id": 8, "amount": {"usd":9.26,"syp":1220}, "currency": "syp",
                  "original_amount": 1220, "method": "cash",
                  "paid_at": "2026-12-17T21:57:13+00:00", "is_voided": false } ],
  "expires_at": null, "finalized_at": "2026-12-17T21:57:13+00:00", "created_at": "2026-12-17T21:57:12+00:00" }
```

- `status`: `draft | final | cancelled | replaced`.
- `items[].price_tier`: the price each line is sold at. The invoice's own
  `price_tier` is only the last value set for all lines (see "Sale").
- `expires_at`: when an unfinished draft is dropped and its stock goes back
  (120 minutes after it was opened); `null` once final or cancelled.
- `payment_status` repeats `payment.status`.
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
- `invoice_number` (v17) is given at `finalize`, in order and without gaps.
  Until then it is `DRAFT-{id}`, a temporary name: never printed or kept. An
  invoice's number is not its `id`.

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
- `total`, `unit_cost` and `line_total` are cost amounts, sent to super
  admins only. The app does not read them.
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
| POST | `/products/{id}` (multipart, admin): `_method=PATCH`, `images[]` | `Product`; adds photos after the current ones, `422 too_many_images` past 6 |
| PATCH | `/products/{id}/images` (admin): `{order: [every id], primary_id}` | `Product` |
| DELETE | `/products/{id}/images/{imageId}` (admin) | `Product`; after the primary one, the next is primary |
| PATCH | `/products/{id}` (admin): `{barcode}`, `{units: [...]}` or `{recognition_texts: [...]}` | `Product` |
| GET | `/units` | `[{id, name, is_active}]`, the units of measure; the app offers the active ones |
| POST | `/products/{id}/stock` (admin): `{type, quantity, note}` | movement (201): `{id, product: {id, name, stock_quantity}, quantity, type, note, …}` |
| POST | `/products/identify` (multipart) | `Identification` |

- `search` matches name, product_code, barcode and manufacturer.
  `category_id` of a main category includes its subcategories.
  `category_key` filters by main category.
- `/products/search` is the type-ahead: `q` is required (`422` without),
  Arabic-aware (prefix, article, taa marbuta), exact barcode and product
  code. The app calls it online with a 300 ms debounce, drops answers to
  older queries, and searches the cached catalog offline. The sale sends
  the `price_tier` a new line would get (`first`), the others `first`; the catalog draws each card from the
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
| `recognition_texts[]` | optional, up to 5 texts, sent as `recognition_texts[0]`… |
| `images[]` | optional, up to 6 files (jpg, png, webp; 4 MB each), the main one first |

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
under their fields. The barcode field has a camera button (the same scanner);
a barcode is checked first with `GET /products/barcode/{code}` and is not
saved when it already belongs to another product. Up to 6 optional photos (camera or photos,
`image_picker`, ADR-0007), scaled to at most 1600 px, JPEG quality 85,
all sent in order as `images[]`. Uploads wait up to 3 minutes, because a
save is never sent twice. The saved
product opens on its page and joins the device cache.

#### Barcode and stock count (admin, product details)

- `PATCH /products/{id} {barcode}` sets the barcode; `null` removes it. It is
  checked first with `GET /products/barcode/{code}`: when another product, or
  another unit, has it, the app says "هذا الباركود مستخدم للمنتج <name>" (the
  unit in brackets) and saves nothing. Barcodes are unique across all
  products and units.
- The barcode of another unit goes in `units`, which **replaces the whole
  list**: the app reads the product first and sends every unit as `{unit_id,
  factor, is_base}`, with `barcode` on the changed one only. A field left out
  stays as it is. Prices and discounts are not sent there.
- "وحدات المنتج" (admin, `PATCH /products/{id} {units}`) defines the units:
  the base one and up to two bigger ones as `{unit_id, factor, is_base,
  first_price, second_price, barcode}`, prices in the product's
  `price_currency` (`null`: not set). `units: []` removes them. An admin never
  sends a discount (`403`). Each barcode is looked up first. Changing the base
  unit while there is stock is `422 base_unit_locked`: the message is shown.
  Field errors are `units.N.field`. "إضافة منتج" sends the same list as
  `units[N][field]` in the multipart body.
- "نصوص العلبة" (admin, `PATCH /products/{id} {recognition_texts: [...]}`)
  **replaces the whole list**; `[]` clears it. Linking text from a photo
  reads the product first and sends its texts plus the chosen ones. More
  than 5 is a `422` on `recognition_texts`; a text's own error (2 to 100
  characters, no " | ") is `recognition_texts.N`. The app limits the fields
  to 100 and drops a "|" between spaces.
- `POST /products/{id}/stock {type: "adjustment", quantity, note}` corrects
  the stock to a counted number: `quantity` is the signed difference in the
  base unit, never 0, and `note` is the reason in Arabic (جرد, تالف, فقدان,
  تصحيح خطأ, or the admin's own text). The app reads the product just before;
  when the stock moved since the sheet opened it shows the new number and asks
  again. Never retried on its own.
- Offline, all are disabled. A worker does not see them (server: `403`).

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

- `method`: `barcode | ai`. `confidence` is 0..1.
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
| Add item | POST | `/invoices/{id}/items` | `{product_id, product_unit_id?, quantity, price_tier?}` or `{barcode, quantity, price_tier?}` |
| Change quantity | PATCH | `/invoices/draft/{id}/items/{item_id}` | `{quantity}` |
| Switch a line's price | PATCH | `/invoices/draft/{id}/items/{item_id}` | `{price_tier, product_unit_id?}` |
| Switch a line's unit | PATCH | `/invoices/draft/{id}/items/{item_id}` | `{product_unit_id}` |
| Remove item | DELETE | `/invoices/draft/{id}/items/{item_id}` | |
| Change customer / notes | PATCH | `/invoices/{id}` | `{customer_id?, notes?}` |
| Price of **all** lines (the app never sends it) | PATCH | `/invoices/{id}` | `{price_tier}` |
| Edit prices (admin) | PUT | `/invoices/{id}/prices` | `{currency: "usd"\|"syp", items: [{id, adjusted_unit_price}]}` (per unit, in `currency`) |
| Finalize | POST | `/invoices/{id}/finalize` | `{payment_mode: "full"\|"debt", payment_currency, payment_method, due_date?}` |
| Cancel a draft | POST | `/invoices/{id}/cancel` | `{reason?}` |
| Scan into the draft | POST | `/invoices/{id}/scan` | multipart `barcode` or `image`, `quantity` |
| Confirm a scan | POST | `/invoices/{id}/scan/{scan_id}/confirm` | `{product_id, product_unit_id?, quantity, price_tier}` |

- Every step returns the whole `Invoice`; the sale screen renders it as is.
- **Price.** The seller chooses the price of each line by hand. A new line
  starts on `first`, whoever the customer is; its switch sends `PATCH
  /invoices/draft/{id}/items/{item_id} {price_tier}` and the server
  recalculates the line and the totals. `404 not_found` for an unknown item.
- **Unit.** `product_unit_id` is `units[].id`; without it the server takes
  the base unit. Every unit of a product has its own line, with `unit_name`,
  `unit_factor` and `base_quantity`. A line moves to another unit at that
  unit's list price. `422 unit_already_in_invoice`: change the other line's
  quantity. `422 unit_draft_only`: the invoice is final. `422 unit_changed`:
  the unit was edited after the line was added; the message is shown, and
  switching the price again sends `product_unit_id` with `price_tier`.
- **Customer.** `PATCH /invoices/{id} {customer_id}` never changes a price.
  The app **never** sends `price_tier` with it: the server would move every
  line to that price.
- **Expiry and cancel.** A draft expires 120 minutes after it was opened and
  its stock goes back; from then on every call answers `404
  draft_not_found`. The seller, or an admin, cancels a draft (`reason`
  optional); another seller's draft is `403`. Cancelling twice is `404
  draft_not_found`.
- **Scan.** The answer is `{scan_id, result: "auto_added" |
  "needs_confirmation", method, confidence, quantity, reason,
  matched_product, candidates, invoice}`. The app sends the barcode the phone
  read (never a photo: photos go to `/products/identify`, and the seller
  confirms). `auto_added` is already on the draft: the app says what was
  added, with "تراجع" (one less on the line, or the line removed). A line
  already there keeps its price. The endpoint knows barcodes only: on
  `product_not_found`, or `price_missing` on the first price, the app looks
  the code up (`/products/barcode/{code}`, which knows product codes too) and
  adds the product as a tapped one. `needs_confirmation` shows the
  candidates; the one picked goes to `/confirm` (the answer is the
  `Invoice`; `scan_already_handled` reloads the draft); with no candidates
  the app offers "بحث بالاسم". The collection has no `needs_confirmation`
  example. A scan is never sent again on its own: after a lost answer the
  draft is read first, so a scan that arrived is not added twice.
- **Finalize.** The app offers only "مدفوعة" (`full`) and "دين" (`debt`,
  needs a customer: `customer_required`). It never sends `partial` or
  `paid_amount` (the server refuses both). A debt is paid later with "تسديد دين".
- **25% warning** (admin, app only, nothing logged): when a new unit price
  is more than 25% below the line's list price for the line's tier, a
  dialog "خصم كبير" / "السعر الجديد أقل من سعر {label} بـ {n}%." with
  "تأكيد السعر" / "تعديل". It never blocks. The list price comes from the
  cached catalog, else `GET /products/{id}`; if neither answers, no warning.
- Errors: `insufficient_stock` (key `quantity`), `price_missing`,
  `below_cost`, `below_min_price`, `invoice_empty`, `draft_not_found`, `customer_required`, `invoice_edit_forbidden`.
- The device stores only the draft id (Hive, per user). Offline: the sale is
  read-only.
- Every seller can cancel their own open draft ("فاتورة جديدة" in the sale,
  "إلغاؤها" on the offer to continue it; reason optional), never a final invoice. The app does not offer cancelling another
  seller's draft.
- The sale shows `expires_at` in local time ("تنتهي 14:05"). After `404
  draft_not_found` it says "انتهت صلاحية هذه الفاتورة" and opens a new draft
  only when asked.
- `POST /invoices` (whole invoice in one request) exists; the app uses the
  draft flow only.

### Invoices

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/invoices?status=&payment_status=&seller_id=&customer_name=&search=&date_from=&date_to=&per_page=&page=` | `PageData<Invoice>` (no items / payments), newest first |
| GET | `/invoices/{id}` | `Invoice` |
| GET | `/invoices/number/{invoice_number}` | `Invoice` (404 `not_found`) |

- Workers get only their own invoices (any `seller_id` is ignored). Admins
  get all, or one seller's with `seller_id`.
- **Drafts are not invoices** (v17, ADR-0010). The list, its total, search and
  `/invoices/number/{n}` know only what was final once; `status=cancelled` is
  final invoices cancelled later. The app also leaves out `status: draft`, and
  `cancelled` with `finalized_at: null`, itself.
- `?status=draft` is the signed-in user's own open drafts, whatever their role;
  `seller_id` changes nothing there.
- A cancelled or expired draft is deleted after 7 days; `GET /invoices/{id}` is
  then 404.
- The new-sale screen looks for the sale the seller left open when the device
  keeps none: `?status=draft&seller_id=<own id>&per_page=100`, for an admin
  too (`seller_id` is for a server older than v17). Rows have no lines, so the one found is read with `GET
  /invoices/{id}`.
- "الديون" (admin) is `?status=final&payment_status=unpaid,partial`.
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
- `422 already_paid`, or `validation_failed` when a payment is shared with other invoices or left credit (only super admin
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
  nothing. Target: `422 customer_required` (Backend follow-up 1).

### Returns (admin)

| Step | Method | Path | Body | `data` |
| --- | --- | --- | --- | --- |
| Tap an item | POST | `/invoices/{id}/items/{item_id}/return` | `{quantity?}` (default: all remaining; `restock` defaults to true) | `{return: Return, invoice: Invoice}` |
| Reissue | POST | `/invoices/{id}/reissue` | `{settlement: "store_credit"\|"refund", refund_currency?, refund_method?, reason?}` | new `Invoice` (201) |
| Returns of an invoice | GET | `/invoices/{id}/returns` | | `[Return]` |

- After reissue the old invoice is `replaced` (`reissue.replaced_by`) and the
  app opens the new one (`reissue.replaces` points back).
- Reissuing a replaced invoice: `422 invoice_replaced` (key `invoice`).
- Returning more than is left: `422 return_quantity_exceeded`.
- `POST /invoices/{id}/returns/scan` exists and settles at once, with no
  settlement choice. The app does not call it: a return scan looks the
  code up, shows its line first, and the admin returns it as always (D8).
- Settlement order: the server reduces the debt first, then gives store
  credit or a refund. After reissue the app shows the settlement from
  `GET /invoices/{old_id}/returns`.

### Daily sales

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/reports/daily-sales?date=` | `{date, scope: "all"\|"own", total: {invoices_count, units_sold, revenue}, sellers: [{seller_id, seller_name, invoices_count, units_sold, revenue}]}` |

- `revenue` is a MoneyPair, shown as sent. An admin gets every seller, a
  worker only their own sales. `date` (`YYYY-MM-DD`) defaults to the server's
  day (follow-up 2).
- Home asks without `date`, and again on a pull and every time it comes back
  on screen (another tab, a page above it such as a sale). It shows the
  `date` the server sent. Nothing is cached.

### Debts (admin)

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| POST | `/invoices/{id}/payments` | `{amount, currency, method}` | `Payment` (201) |

- "تسديد دين" uses `POST /invoices/{id}/payments`; the invoice keeps its
  number. Admin only (a worker gets `403`); methods `cash | card |
  bank_transfer`. A debt can be paid in several payments; after the first one the
  status is "مدفوعة جزئياً".
- Paying more than due: `422 amount_exceeds_due` (key `amount`); the app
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

- `GET /purchases` answering `404` means an old deploy: the list
  says "فواتير الشراء غير متاحة على الخادم حالياً" with a retry.
- Each line has `product_id` or `barcode`, `quantity` and `unit_cost`
  (required, in `currency`); `first_price` / `second_price` are optional new
  selling prices.
- A line of a product with units has `product_unit_id` (or the unit's own
  barcode): `quantity`, `unit_cost` and the new prices are then for that unit.
  `total_quantity` and the stock are in the base unit.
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

## Not used by the app

Dashboard-only in the collection: set exchange rate and its history,
category create/update/delete, product update/delete, stock adjustments
and movements, purchase cancel, `POST /invoices` (one request), editing a
final invoice, cancelling a final invoice, returns list,
`/invoices/{id}/settle`, customer payments / pay on account / apply credit,
debts list, payments list and void, every report except daily sales, users,
the bulk move of products, the Excel stock import.

## Backend follow-ups

v14 shipped the earlier list (line prices, draft expiry and cancel, hidden
purchase costs, no partial payment, category keys and price labels, 2-decimal
USD, photos). Still open:

1. `PATCH /invoices/{id}/payment-status` with `{payment_status: "unpaid"}`
   should answer `422 customer_required` when the invoice has no customer
   (walk-in). The collection does not show it; the app never offers it.
2. `GET /reports/daily-sales` counts a UTC day, so sales after midnight in
   Syria fall on the day before. Saleh is sending this fix (2026-12-24). The
   app shows the server's day.
3. `POST /invoices/{id}/returns/scan` settles at once: a settlement choice
   (`store_credit | refund`) is needed before the app can use it.
4. An example of a scan that answers `needs_confirmation`.
5. `customer.price_tier` is still required: make it optional.
6. The shared-payment `422` on payment status sends `validation_failed`, so
   the app can only show the message.
7. `PATCH /invoices/{id}` should accept `{customer_id: null}` to take the
   customer off a draft.
8. `Idempotency-Key` on money POSTs (finalize, payments, payment status,
   returns, reissue, purchases). Until then the app never retries POST / PUT /
   PATCH / DELETE.
9. Invoices carry no discount an admin or a worker may see (`totals.real` goes to
   super admins only), so the printed receipt cannot show "الخصم". Send a
   ready-made `totals.discount` (a money pair, 0 when there is none).
