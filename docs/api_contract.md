# API contract (Laravel)

Source of truth: the backend's Postman collection "Medical Warehouse API
Copy 2" (2026-12-11). This file writes down the part the mobile app uses, with
the exact Laravel names. If this file and the collection differ, the
collection wins and this file is fixed. Decisions: ADR-0005 (answers from
Saleh, 2026-12-13). What Laravel still has to change is listed under
"Backend follow-ups" at the end.

Contract tests feed the collection's example responses to every `RepoImpl`
as JSON fixtures (`test/fixtures/api/`; example tokens replaced by
`test-token`).

## Conventions

- Base URL: `API_BASE_URL` from `--dart-define`, including the version prefix
  (local example: `http://127.0.0.1:8000/api/v1`).
- Auth: Sanctum token, `Authorization: Bearer <token>`. `Accept:
  application/json` on every request.
- Keys are snake_case. Dart models use `fieldRename: FieldRename.snake`, so a
  Dart name is the camelCase of the key (`product_code` → `productCode`).
- Enums are sent as plain strings, with a sibling `*_label` in Arabic for
  display (`role` + `role_label`, `status` + `status_label`, …). The app shows
  the label and branches on the value.
- Dates: ISO 8601 with offset (`2026-12-11T19:59:28+00:00`); due dates are
  `YYYY-MM-DD`.
- Ids are integers.
- Paged lists take `per_page` and `page`.

### Envelope

Every response, success or error, has exactly four keys:

```json
{ "success": true, "code": 200, "message": "تم جلب البيانات بنجاح.", "data": {} }
```

- `code` is the real HTTP status.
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
{ "usd": 57.8556, "syp": 7694 }
```

- The server computes and rounds both values. The app never converts,
  adds, multiplies or rounds them.
- Values are JSON numbers. USD has up to 4 decimals (`1.0526`); SYP may have
  decimals (`332.5`). The app parses each through its decimal text into an
  integer, never through `double`.
- Display only: USD with 2 decimals (`$57.86`), SYP with no decimals
  (`7,694 ل.س`). This is formatting, not rounding of the value; there is no
  money arithmetic in `lib/`. Laravel will round on the server later.
- Dart: `MoneyPair { Money usd; Money syp }`.

## Errors

`ApiErrorType` comes from the HTTP status; `ApiError.code` is
`data.error_code`; `ApiError.fieldErrors` is `data.errors`; `ApiError.message`
is `message`. Bodies are never logged.

| Status | `error_code` | When | App |
| --- | --- | --- | --- |
| 401 | `invalid_credentials` | Wrong email/password on `POST /auth/login` | Login form error; **not** a session expiry |
| 401 | `unauthenticated` | Missing, expired or revoked token | Clear the session, go to login |
| 403 | `forbidden` | Role not allowed | Message; specific texts below |
| 404 | `not_found` | Missing record or route (message names it) | Not-found state |
| 404 | `product_not_found` | Unknown product id, barcode or code | "Search by name" offer on scan |
| 404 | `draft_not_found` | Unknown draft, or the invoice is no longer a draft | Drop the stored draft id, start over |
| 422 | `validation_failed` | Any FormRequest failure; `errors` per field | Field errors in forms |
| 422 | `insufficient_stock` | Quantity above stock; key `quantity` or `items.{i}.quantity` | Line error |
| 422 | `below_cost` | Price under cost (only super admin may); message has no figure | Line error |
| 422 | `customer_required` | Debt or partial payment without a customer | Ask for a customer |
| 422 | `return_window_closed` | Return after `returns.window_days` | Message |
| 429 | `too_many_requests` | Throttling (login 5/min); `Retry-After` header | Message with wait |
| 503 | `service_busy` | Image recognition (Gemini) down | Retry later; barcode still works |
| 500 | `server_error` | Anything unexpected | Generic error + retry |

App-specific `403` texts while Laravel forbids actions the app allows:

| Action | Text |
| --- | --- |
| Worker edits a price in a draft (`PUT /invoices/{id}/prices`) | "تعديل السعر غير متاح لحسابك حالياً" |
| Worker opens another worker's invoice (`GET /invoices/{id}`, `/invoices/number/{n}`) | "هذه الفاتورة لبائع آخر" |
| Worker returns an item (`POST /invoices/{id}/items/{item}/return`) | "الإرجاع غير متاح لحسابك حالياً" |
| Worker edits a customer (`PUT /customers/{id}`) | "تعديل الزبون غير متاح لحسابك حالياً" |
| Worker cancels a draft (`POST /invoices/{id}/cancel`) | "إلغاء الفاتورة غير متاح لحسابك حالياً" |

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

```json
{ "id": 3, "name": "مضادات حيوية", "parent": { "id": 1, "name": "أدوية" } }
```

Inside a product. `parent` is `null` for a main category. `price_group`
(`dental | pharmacy`) is not sent yet; until it is, the group comes from the
main category id in `k_price_groups.dart`.

### Product

```json
{ "id": 4, "name": "أموكسيسيلين 500 ملغ (16 كبسولة)", "product_code": "MED-004",
  "manufacturer": "Asia Pharma", "barcode": "6291000000134",
  "description": "مضاد حيوي واسع الطيف",
  "image_url": "http://127.0.0.1:8100/images/products/med-004.jpg",
  "category": { "id": 3, "name": "مضادات حيوية", "parent": { "id": 1, "name": "أدوية" } },
  "prices": { "student": {"usd":1.5,"syp":199.5}, "doctor": {"usd":1.55,"syp":206},
              "pharmacist": {"usd":1.4,"syp":186}, "public": {"usd":1.75,"syp":233} },
  "stock_quantity": 190, "min_stock_alert": 30, "is_low_stock": false,
  "is_active": true, "created_at": "2026-12-11T19:59:28+00:00" }
```

- `barcode`, `description`, `image_url`, `manufacturer` may be `null`.
- `prices.cost` is sent to admins on `GET /products/{id}`. The app ignores it:
  it is not a field of `ProductPrices`, so it is never read, shown or cached.
- `price` (`{tier, tier_label, usd, syp}`) appears only when the list is
  called with `price_tier`; the app does not send `price_tier` and uses the
  price-group function instead.
- Inactive products (`is_active: false`) are hidden from the catalog and the
  sale.

### Customer

```json
{ "id": 11, "name": "د. ياسر عبد الله", "shop_name": "صيدلية الحياة",
  "role": "pharmacist", "role_label": "صيدلي", "phone": "0944999888",
  "address": "دمشق - المالكي", "notes": null, "created_at": "2026-12-11T19:59:31+00:00" }
```

`role`: `student | doctor | pharmacist | public`. `shop_name`, `address`,
`notes` may be `null`. Inside an invoice the customer has only `id, name,
shop_name, role, role_label, phone`.

### Invoice

```json
{ "id": 13, "invoice_number": "INV-202612-00013",
  "status": "final", "status_label": "نهائية",
  "price_tier": "pharmacist", "price_tier_label": "صيدلي",
  "exchange_rate": 133,
  "customer": { "id": 11, "name": "...", "shop_name": "...", "role": "pharmacist", "role_label": "صيدلي", "phone": "..." },
  "seller": { "id": 3, "name": "سامر (وركر)" },
  "totals": { "real": {"usd":57.8,"syp":7686}, "adjusted": {"usd":57.8556,"syp":7694} },
  "payment": { "status": "paid", "paid": {"usd":57.8556,"syp":7694}, "due": {"usd":0,"syp":0},
               "summary": "دفع 57.86 من 57.86 $ (7694 من 7694 ل.س)", "due_date": null, "is_overdue": false },
  "returns": { "window_days": 30, "deadline": "2027-01-10T23:59:59+00:00", "is_window_open": true,
               "returned": {"usd":0,"syp":0} },
  "reissue": { "reason": null, "reason_label": null, "replaces": null, "replaced_by": null },
  "notes": "تسليم بكرا",
  "items": [ { "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
               "quantity": 2, "returned_quantity": 0, "returnable_quantity": 2,
               "real_unit_price": {"usd":1.1,"syp":146}, "adjusted_unit_price": {"usd":1.1278,"syp":150},
               "real_line_total": {"usd":2.2,"syp":292}, "adjusted_line_total": {"usd":2.2556,"syp":300} } ],
  "payments": [ { "payment_id": 8, "amount": {"usd":57.8556,"syp":7694}, "currency": "syp",
                  "original_amount": 7694, "method": "cash",
                  "paid_at": "2026-12-11T19:59:31+00:00", "is_voided": false } ],
  "finalized_at": "2026-12-11T19:59:31+00:00", "created_at": "2026-12-11T19:59:31+00:00" }
```

- `status`: `draft | final | cancelled | replaced`.
- `price_tier`: `student | doctor | pharmacist | public`.
- `customer` is `null` for a walk-in sale (tier `public`).
- `totals.real` = list prices; `totals.adjusted` = after price edits. The
  amount the customer owes is `adjusted`. A line is edited when
  `adjusted_unit_price` differs from `real_unit_price`.
- `payment.status`: `unpaid | partial | paid`. An unknown value shows
  `payment.summary`.
- `payment_method` / `payments[].method`: `cash` (default, "نقدي") |
  `bank_transfer` ("تحويل بنكي"). The app always sends it.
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
  "total": {"usd":3,"syp":399},
  "settlement": { "debt_reduced": {"usd":0,"syp":0}, "store_credit": {"usd":0,"syp":0},
                  "refund": { "usd": 0, "currency": null, "amount": null, "method": null } },
  "deferred": true, "reissued_invoice_id": null, "reason": null, "window_overridden": false,
  "returned_at": "2026-12-11T19:59:32+00:00",
  "items": [ { "invoice_item_id": 37, "product_id": 9, "product_name": "...", "quantity": 1,
               "restocked": true, "unit_price": {"usd":3,"syp":399}, "line_total": {"usd":3,"syp":399} } ] }
```

`settlement.refund` is **not** a MoneyPair: it is its own type
`RefundModel {usd, currency, amount, method}`. `deferred: true` = tapped,
waiting for reissue.

### Payment

```json
{ "id": 10, "currency": "usd", "amount": 5, "value": {"usd":5,"syp":665},
  "exchange_rate": 133, "method": "cash", "note": null,
  "paid_at": "2026-12-11T19:59:32+00:00", "is_voided": false, "voided_at": null, "void_reason": null,
  "allocations": [ { "invoice_id": 16, "invoice_number": "INV-202612-00016", "amount_usd": 5 } ] }
```

`amount` is in `currency`; `value` is the server's pair.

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
| GET | `/exchange-rates/current` | `{usd_to_syp: 150, currency: "SYP"}` |

Shown for information only; the app never converts with it. Setting the rate
is dashboard-only. Changing it reprices open drafts on the server.

### Categories

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/categories?tree=1` | `[ {id, name, type: "category", parent_id: null, description, sort_order, is_active, products_count, subcategories: [ {id, name, type: "subcategory", parent_id, …} ], created_at} ]` |

The catalog filter is two levels: main category, then subcategory.
`products_count` of a main category counts only products placed on it
directly (0 in the examples).

### Products

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/products?search=&category_id=&manufacturer=&low_stock=0\|1&per_page=&page=` | `PageData<Product>` |
| GET | `/products/{id}` | `Product` |
| GET | `/products/barcode/{code}` | `Product` (404 `product_not_found`) |
| POST | `/products/identify` (multipart) | `Identification` |

- `search` matches name, product_code, barcode and manufacturer.
  `category_id` of a main category includes its subcategories.
- Manufacturer filter options are built from the cached catalog until
  Laravel adds a manufacturers endpoint.
- `/products/barcode/{code}` accepts a barcode or a product_code. The app
  URL-encodes `code` as one path segment.
- Product create / update / delete, purchases and stock adjustments are
  dashboard-only; they are not in the app.

`POST /products/identify`, multipart: `image` (file) or `barcode` (text).

```json
{ "found": true, "method": "image", "confidence": 0.91, "barcode_read": null,
  "reason": "العلبة والاسم مطابقان للمنتج",
  "product": { …Product without category… },
  "candidates": [],
  "matches": [ { "rank": 1, "product_id": 1, "name": "...", "product_code": "MED-001",
                 "manufacturer": "GSK", "barcode": "6291000000103", "confidence": 1,
                 "stock_quantity": 218, "prices": { … }, "image_url": "..." } ] }
```

- `method`: `barcode | image`. `confidence` is 0..1.
- The app lists `matches` (ranked) only and the worker confirms one; it
  never adds a product automatically. No match: "لم نتعرّف على المنتج" with
  a "بحث بالاسم" action.
- `503 service_busy`: recognition is down; barcode scanning still works.
- `422 validation_failed` when neither `image` nor `barcode` is sent.

### Customers

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| GET | `/customers?search=&role=&per_page=&page=` | | `PageData<Customer>` |
| GET | `/customers/{id}` | | `Customer` |
| POST | `/customers` | `{name, role, shop_name?, phone, address?, notes?}` | `Customer` (201) |
| PUT | `/customers/{id}` | same as POST | `Customer` |
| DELETE | `/customers/{id}` | | `null` |

- `search` matches name, shop_name and phone; `role` filters.
- Workers add and edit customers; on `403` from `PUT` the app shows
  "تعديل الزبون غير متاح لحسابك حالياً". Delete is admin-only.

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/customers/{id}/account` (admin, on customer details) | `{customer, invoiced, paid, outstanding_debt, overdue_debt, credit, net_balance, open_invoices_count, open_invoices: [{id, invoice_number, finalized_at, due_date, is_overdue, payment_status, total, paid, due}]}` (amounts are MoneyPairs) |

### Sale (server draft)

| Step | Method | Path | Body |
| --- | --- | --- | --- |
| Open | POST | `/invoices/draft` | `{customer_id?, price_tier?, notes?}` |
| Add item | POST | `/invoices/{id}/items` | `{product_id, quantity}` or `{barcode, quantity}` |
| Change quantity | PATCH | `/invoices/{id}/items/{item_id}` | `{quantity}` |
| Remove item | DELETE | `/invoices/{id}/items/{item_id}` (to confirm with backend; the quantity goes back to stock) | |
| Change tier / notes | PATCH | `/invoices/{id}` | `{price_tier?, notes?}` |
| Change customer | PATCH | `/invoices/{id}` | `{customer_id}` |
| Edit prices | PUT | `/invoices/{id}/prices` | `{currency: "usd"\|"syp", items: [{id, adjusted_unit_price}]}` (price per unit, in `currency`) |
| Finalize | POST | `/invoices/{id}/finalize` | `{payment_mode, paid_amount?, payment_currency, payment_method?, due_date?}` |
| Cancel | POST | `/invoices/{id}/cancel` | |

- Every step returns the whole `Invoice`; the sale screen renders it as is.
- `price_tier` defaults to the customer's role (`public` with no customer).
  Changing it reprices lines still on list price.
- `payment_mode`: `full | partial | debt`. `paid_amount` is in
  `payment_currency` (`usd | syp`). Paying in SYP uses the rounded SYP
  total. Partial and debt need a customer (`customer_required`).
- Errors: `insufficient_stock` (key `quantity`), `below_cost`,
  `draft_not_found`, `customer_required`, `403` on prices for workers.
- Changing the customer (`PATCH {customer_id}`): the app also sends
  `price_tier` = the new customer's role, unless the user changed the tier by
  hand in this draft.
- The device stores only the draft id (Hive, per user). Offline: the sale is
  read-only.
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

### Returns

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

### Debts

| Method | Path | Body | `data` |
| --- | --- | --- | --- |
| POST | `/invoices/{id}/payments` | `{amount, currency, method}` | `Payment` (201) |

- "تسديد دين" uses `POST /invoices/{id}/payments`; the invoice keeps its
  number.
- Paying more than due: `422 validation_failed` (key `amount`); the app
  shows the server's message under the amount field.
- The app shows "تسديد دين" on a final invoice whose `payment.due.usd` is
  not zero, for workers and admins. "كامل المتبقي" sends
  `payment.due[currency]` exactly as the server sent it. After a payment
  the app reads `GET /invoices/{id}` again for the new remaining (the
  `Payment` response has no invoice) and prints a payment receipt.
- `POST /invoices/{id}/settle` (issues a new invoice) is not used for now.

| Method | Path | `data` |
| --- | --- | --- |
| GET | `/customers/{id}/account` (admin) | the account (see Customers) |

- The customer account opens from the admin's customer details ("عرض حساب
  الزبون"); a worker gets `403` and sees "حساب الزبون متاح للمدير فقط.".

## Not used by the app

Dashboard-only in the collection: set exchange rate and its history,
category create/update/delete, product create/update/delete, stock
adjustments and movements, `POST /invoices` (one request), returns list,
`/invoices/{id}/settle`, customer payments / pay on account / apply credit,
debts list, payments list and void, reports, users.

## Backend follow-ups

What Laravel should change or confirm. The app already handles today's
behaviour; each item says what the app does until then.

### Permissions (workers)

- Workers get `403` on: price adjust (`PUT /invoices/{id}/prices`), item
  return, customer update, draft cancel, and opening another worker's
  invoice (needed for the return and debt search). Laravel should allow
  these. The app keeps each action and shows its own message on the `403`
  (CLAUDE.md section 1).
- Payments: confirm whether a worker may `POST /invoices/{id}/payments` on
  their own invoice. The collection shows no `403`; the app allows it and
  shows "تسديد الدين غير متاح لحسابك حالياً" on a `403`.
- Exchange-rate edit permission: to be decided later.

### Drafts and sales

- **HIGH PRIORITY:** workers cannot cancel their drafts and drafts never
  expire, so stock stays reserved. Allow workers to cancel their own drafts,
  and auto-cancel drafts after a timeout.
- `PATCH /invoices/{id}` should accept `{customer_id: null}` to take the
  customer off a draft. Until then the sale's customer picker has no
  "زبون نقدي" row once a draft exists, and a worker who picked the wrong
  customer is stuck with it (draft cancel is `403` for workers).
- Confirm `DELETE /invoices/{id}/items/{item}`.
- Send the discount amount ready-made on each item (and the invoice
  total discount). Until then the receipt prints "قبل الخصم" with the list
  total next to a lowered line, because the app may not subtract amounts;
  with it the receipt can print "خصم X" again.

### Money

- Round amounts on the server: SYP integer, USD 2 decimals. Until then the
  app shows USD with 2 decimals and SYP with none (display only), and
  "كامل المتبقي" sends the remaining exactly as sent.
- `Idempotency-Key` on money POSTs (draft finalize, payments, returns,
  reissue). Until then the app never retries POST / PUT / PATCH / DELETE,
  on its own or with a retry button.

### Returns and debts

- Reissue after a return the invoice's debt fully covers: the app sends
  `settlement: store_credit` (nothing is left to refund). Confirm Laravel
  accepts that, or make `settlement` optional when the debt takes it all.
- Confirm what `payment.due` a `replaced` invoice returns. The app hides
  "المتبقي" on a replaced invoice and links to the new one instead.
- `POST /customers/{id}/apply-credit` (not built in the app): the
  collection sends no body and returns `{applied: {usd, syp},
  invoices_touched}`, called with the admin token only. Confirm:
  - which open invoices are paid first (oldest, overdue, other);
  - whether it is admin-only (workers get `403`);
  - what it answers when there is no credit or no debt.

### Catalog

- Add `price_group` (`dental | pharmacy`) on main categories and apply the
  customer price rule on the server. Until then the app uses
  `k_price_groups.dart`.
- A manufacturers list endpoint.
