# API contract (Laravel)

The endpoints the app expects. The app is built against fake repositories
first; each endpoint is added here, in the same pull request, before the
Retrofit web service (`features/<feature>/web_services/`) that calls it. The backend is aligned to this file.

## Conventions

- Base URL: `API_BASE_URL` (for example `https://example.com/api`).
- Auth: Laravel Sanctum personal access token,
  `Authorization: Bearer <token>`. `Accept: application/json` on every request.
- Language: `Accept-Language: ar`. Server messages meant for the user are in Arabic.
- Money: integers in minor units, never floats.
  USD in cents (`4992` = $49.92), SYP in whole lira (`188500` = 188,500 ل.س).
  Field names end in `_usd_cents` or `_syp`.
- Exchange rate: integer SYP per 1 USD.
- Dates: ISO 8601 UTC strings.
- Ids: integers.
- Pagination: Laravel default (`data`, `links`, `meta`).

## Errors

Repos return `ApiResult`; a failure carries an `ApiError` whose
`ApiErrorType` is:

| Status | Meaning | `ApiErrorType` |
| --- | --- | --- |
| 401 | Missing or expired token | `unauthorized` (app signs out) |
| 403 | Role lacks the permission | `permission` |
| 404 | Resource not found | `notFound` |
| 409 | Conflicts with the server's state | `conflict` (with `code`) |
| 422 | Validation error | `validation` (with `fieldErrors`) |
| 5xx | Server failure | `server` |
| timeout / no network | Connection problem | `timeout` / `network` |
| bad response data | Response fails validation | `unknown` |

422 body (Laravel default):

```json
{
  "message": "البيانات غير صالحة",
  "errors": { "price_usd_cents": ["السعر أقل من سعر التكلفة"] }
}
```

Machine codes. The app never compares `message` strings; where it must
know *why* a request failed it reads codes, which Laravel adds next to
its default body:

- `code`: the reason for the whole request (`rate_changed`,
  `invalid_sale`). Sent with `409` and, where documented, `422`.
- `error_codes`: one code per field, keyed like `errors`
  (`"lines.1.quantity": "insufficient_stock"`).

```json
{
  "message": "تعذّر حفظ الفاتورة",
  "code": "invalid_sale",
  "errors": { "lines.1.quantity": ["الكمية أكبر من المتوفر (6)"] },
  "error_codes": { "lines.1.quantity": "insufficient_stock" }
}
```

`409` body: `{ "message": "...", "code": "rate_changed" }`.

## Endpoints

### Objects

`user`:

```json
{
  "id": 12,
  "name": "سامر الخطيب",
  "email": "worker@demo.local",
  "role": "worker",
  "permissions": ["create_sales_invoice", "manage_customers", "create_return"]
}
```

- `role`: `worker` or `admin`. Any other value is rejected by the app.
- `permissions`: the server's list wins. Unknown names are ignored, so the
  server can add permissions before the app knows them. If the list is
  missing, the app uses the role's defaults (worker:
  `create_sales_invoice`, `manage_customers`, `create_return`; admin: all).
- Permission names: `view_wholesale_price`, `manage_products`,
  `create_sales_invoice`, `create_purchase_invoice`, `manage_customers`,
  `edit_credit_limit`, `view_debts`, `delete_customer`, `record_payment`,
  `sell_below_cost`, `create_return` (Phase 4b), `correct_payment` (Phase 4b,
  Admin).

### Authentication

#### `POST /auth/login`

No token. Request:

```json
{ "email": "worker@demo.local", "password": "Worker123!", "device_name": "dental_warehouse_mobile" }
```

The app checks first that the email is well formed and the password has
at least 8 characters. There is no password reset in the app: Admin or
Super Admin resets passwords from the dashboard.

`200`:

```json
{ "token": "12|plain-text-sanctum-token", "user": { "...": "user" } }
```

Errors: `422` with `errors.email` for wrong credentials (the message is
shown to the user as sent), `429` after too many attempts.

#### `GET /auth/me`

Bearer token. `200`: `{ "data": { "...": "user" } }`.
`401` when the token is expired or revoked: the app deletes its token and
shows the login screen. Any other failure keeps the token so the user can
retry.

#### `POST /auth/logout`

Bearer token. Revokes the current token. `204`, no body.
The app deletes its token whatever the answer is.

### Customers

Every role with `manage_customers` lists, searches, adds and edits
customers. Credit limits and deleting are Admin-only (permissions
`view_debts`, `edit_credit_limit`, `delete_customer`); the server enforces
them with `403`.

`customer`:

```json
{
  "id": 1,
  "name": "عيادة الشفاء التخصصية",
  "type": "clinic",
  "phone": "0944123456",
  "phone2": "0112223344",
  "address": "دمشق - المزة",
  "organization": "عيادة الشفاء التخصصية",
  "notes": null,
  "credit_limit": { "usd_cents": 150000, "syp": 5000000 }
}
```

- `type`: `clinic`, `dentist`, `student` or `other`.
- `phone`: digits with an optional leading `+`, 7 to 15 digits. The app
  sends it normalised (no spaces, ASCII digits).
- `organization`: clinic name for clinics and dentists, university for
  students.
- `credit_limit`: **left out** for users without `view_debts`. A `null`
  amount means no limit in that currency.

#### `GET /customers?q=&page=`

Bearer token. `q` matches name, phone, phone2 or organization. Laravel
pagination: `{ "data": [customer], "meta": { "current_page": 1, "last_page": 3 } }`.

#### `GET /customers/{id}`

`200`: `{ "data": customer }`. `404` if missing.

#### `POST /customers` and `PATCH /customers/{id}`

Body: `name`, `type`, `phone` (required), `phone2`, `address`,
`organization`, `notes` (nullable). `200`/`201`: `{ "data": customer }`.
Errors: `403` without `manage_customers`, `404`, `422` with field errors.

#### `PATCH /customers/{id}/credit-limit`

Body: `{ "usd_cents": 20000, "syp": null }` (non-negative or null).
`200`: `{ "data": customer }`. `403` without `edit_credit_limit`, `404`,
`422`.

#### `DELETE /customers/{id}`

`204`. `403` without `delete_customer`, `404`. Deleting a customer with
open debts is refused with `409` (to be detailed with debts).

### Catalog

Every signed-in role reads the catalog. Adding and editing products comes
with the Admin product phase.

`product`:

```json
{
  "id": 1,
  "name": "كومبوزيت ضوئي فيلتك Z350 XT لون A2",
  "sku": "CMP-101",
  "barcode": "6291000000001",
  "internal_code": null,
  "category_id": 1,
  "brand_id": 1,
  "unit": "محقنة",
  "stock_quantity": 40,
  "low_stock_threshold": 10,
  "retail_usd_cents": 4500,
  "student_usd_cents": 4000,
  "wholesale_usd_cents": 3200
}
```

- `barcode`: `null` for products without a manufacturer barcode. GTINs
  are stored in the form the app looks them up with (see "Product codes"):
  UPC-A and GTIN-14 with a leading 0 as 13 digits.
- `internal_code` (Phase 5): the warehouse label, `DW-000123`, or `null`.
  Every product without `barcode` gets one; others may.
- `brand_id`: may be `null`.
- Stock status is derived, never sent: `out` at 0 or below, `low` at or
  below `low_stock_threshold`, otherwise `in`. `low_stock_threshold` 0
  means never low.
- `wholesale_usd_cents` (cost price) is **left out** (key absent, not
  null) for users without `view_wholesale_price`. The app does not store
  it on the device.
- Prices are USD cents, never negative. The app rejects a product with a
  negative or missing `retail_usd_cents` / `student_usd_cents`.

#### `GET /products?q=&category[]=&brand[]=&stock[]=&barcode=&page=`

Bearer token. Laravel pagination:
`{ "data": [product], "meta": { "current_page": 1, "last_page": 3, "total": 57 } }`.
`meta.total` (every match across pages) drives the filter sheet's live count ("عرض 24 منتجاً"); if it is missing the button falls back to "عرض النتائج".

- `q`: every word must appear in the name or SKU (contains), **or** `q`
  is a prefix of the barcode. Arabic is folded on both sides before
  comparing: أ إ آ ٱ → ا, ة → ه, ى → ي, diacritics and tatweel removed,
  Arabic-Indic digits as ASCII, case-insensitive.
- `category[]`, `brand[]`: ids; several values mean any of them.
- `stock[]`: `in`, `low`, `out`; several values mean any of them.
- `barcode`: `has` (only products with a barcode) or `none`.
- Different filters combine with AND. Missing parameters mean no filter.
- Search runs on the server (about 800 products); the app only searches on
  the device when offline, over the products it has seen.

#### `GET /products/{id}`

`200`: `{ "data": product }`. `404` if missing.

#### `GET /catalog/filters`

`200`:

```json
{
  "categories": [{ "id": 1, "name": "حشوات وكومبوزيت", "tint": 0 }],
  "brands": [{ "id": 1, "name": "3M" }]
}
```

`tint` picks the thumbnail colour (any non-negative integer). Entries with
a bad id or a blank name are skipped by the app.

### Product codes and recognition (Phase 5)

#### Internal label codes

For the ~150 products without a manufacturer barcode the warehouse prints
its own label. The dashboard prints them; the app scans them.

- Format: `DW-` and exactly 6 digits, upper case: `DW-000001` to
  `DW-999999`. Regex `^DW-\d{6}$`; `DW-000000` is not used.
- Assigned by the server once, never changed or reused, unique. Separate
  from `id` and `sku`.
- Label: Code 128 symbol of the exact text `DW-000123`, the same text
  printed under the bars, product name above. Fits an 80 mm thermal
  label.
- The app reads it case-insensitively and sends it upper case.

#### What the scanner sends (`code`)

The app classifies every scan before asking the server
(`core/logic/business/recognition/product_code.dart`):

| Scanned | Sent as `code` |
| --- | --- |
| `DW-000123` | `DW-000123` |
| EAN-13 / EAN-8 with a valid check digit | as scanned |
| UPC-A (12 digits) | `0` + the 12 digits (EAN-13 form) |
| GTIN-14 starting with `0` | the last 13 digits |
| GS1 DataMatrix / UDI (`01` + GTIN-14 + lot, expiry …) | the GTIN, as above |
| Anything else (other Code 128, QR text) | trimmed text |

A GTIN with a wrong check digit, or a broken `DW-` code, is a misread:
the app asks the worker to scan again and calls nothing.

#### `GET /products/by-code?code=`

Bearer token, every signed-in role. Matches `barcode` or `internal_code`
exactly. `code` is a query parameter (not a path segment) so scanned text
with spaces or `/` arrives intact.

- `200`: `{ "data": product }` (wholesale rules as in Catalog).
- `404`: `{ "message": "...", "code": "product_not_found" }`. The app
  shows "لم نجد منتجاً بهذا الرمز" with "بحث بالاسم".

Offline, the app looks the code up in its cached catalog instead.

#### `POST /products/recognize`

Bearer token, every signed-in role. Image similarity for a photo of a
product (the `ImageSimilarityRecognizer`). Not a money record: the app
never retries it automatically.

Request: `multipart/form-data`

- `image` (required): JPEG, longest side 1024 px, about 80 % quality,
  at most 1 MB.
- `ocr_text` (optional): text the phone already read on the box, as a
  hint. Latin script only (ML Kit).

`200`:

```json
{
  "candidates": [
    { "product_id": 12, "score": 0.86, "reason": "image" },
    { "product_id": 14, "score": 0.61, "reason": "image+text" }
  ]
}
```

- At most 5 candidates, best first. `score` is a number from 0 to 1.
  Unknown product ids and bad entries are skipped by the app; an empty
  list means "no idea" (not an error).
- `reason` is free text for logs; it is never shown.
- `413`: image too large. `422` with `code: unreadable_image`: not an
  image, or too dark / blurred to use.

The app merges these candidates with its own barcode and text results,
shows the top 3 to 5 and **always asks the worker to confirm** one. The
server never adds anything to an invoice. Photos are not stored by the
app after recognition; the server should not keep them either unless
the warehouse decides otherwise.

### Exchange rate

#### `GET /exchange-rate`

Bearer token. `200`: `{ "syp_per_usd": 13000, "updated_at": "2026-12-09T08:00:00Z" }`.
`syp_per_usd` is a positive integer set by the Super Admin. SYP prices are
`USD × rate`, rounded half away from zero to 1 SYP, only on the device.
A rate of 0 or below is rejected; the app then shows USD prices.

### Sales invoices

Every role with `create_sales_invoice` sells. A saved invoice is never
edited: returns and payment corrections are separate documents (Phase 4b).

Invoice amounts are in the invoice's `currency` (`SYP` or `USD`), as
integer minor units of that currency (SYP: lira, USD: cents). Their names
end in `_minor`.

`sale_invoice`:

```json
{
  "id": 501,
  "number": "S-000501",
  "created_at": "2026-12-09T10:00:00Z",
  "currency": "SYP",
  "price_tier": "retail",
  "exchange_rate": 13000,
  "payment_type": "partial",
  "total_minor": 1170000,
  "paid_minor": 500000,
  "debt_added_minor": 670000,
  "customer": { "id": 2, "name": "د. ليلى حداد" },
  "created_by_name": "سامر الخطيب",
  "lines": [
    {
      "product_id": 1,
      "name": "كومبوزيت ضوئي فيلتك Z350 XT لون A2",
      "unit": "محقنة",
      "quantity": 2,
      "unit_price_minor": 585000,
      "base_price_minor": 585000,
      "total_minor": 1170000
    }
  ]
}
```

- `price_tier`: `retail` or `student` (never `wholesale`).
- `exchange_rate`: the SYP-per-USD rate locked when the sale was started
  (the snapshot). Both currencies are derived from it.
- `payment_type`: `cash`, `credit` or `partial`.
  `paid_minor + debt_added_minor = total_minor`, and `total_minor` is the
  sum of the lines' `total_minor`. The debt is recorded in `currency`.
- `customer`: `null` for a cash sale to "زبون نقدي". The name is a
  snapshot.
- `base_price_minor`: the line's tier price in `currency` at
  `exchange_rate`, as the server computed it when saving (the snapshot).
  A line is "overridden" (سعر معدّل) when `unit_price_minor` differs from
  it. The product's own price never changes from a sale.
- The app rejects an invoice whose amounts are negative or do not add up.

#### `POST /sales-invoices`

Headers: `Idempotency-Key: <uuid v4>` (required). The app generates one
key per draft and sends it with every attempt to save that draft.

Body:

```json
{
  "customer_id": 2,
  "currency": "SYP",
  "price_tier": "retail",
  "exchange_rate": 13000,
  "payment": { "type": "partial", "paid_minor": 500000 },
  "lines": [
    {
      "product_id": 1,
      "quantity": 2,
      "unit_price_minor": 585000,
      "base_price_minor": 585000
    }
  ]
}
```

- `customer_id`: always sent; `null` only for a cash sale.
- `payment.paid_minor`: only for `partial`; more than 0 and less than the
  total.
- `base_price_minor`: what the app showed as the base price. The server
  recomputes the base price from the product and stores its own figure.
- The server re-checks everything below; the app checks the same rules
  first, so these errors are rare.

Idempotency:

- The server keeps each key for at least 24 hours, per user.
- A key the server already **saved** returns that same invoice with `200`
  (instead of `201`) and changes nothing: no second invoice, no second
  stock or debt change.
- A refused attempt (`4xx`) is not remembered, so after the user fixes a
  line the app saves again with the same key.
- Because of this the app may resend this POST, with the same key, after
  a timeout or a dropped connection. It never resends after a `4xx` or a
  `5xx`.

Answers:

- `201` (new) or `200` (same key): `{ "data": sale_invoice }`. The stock
  of every line is lowered and the debt is added to the customer.
- `403` without `create_sales_invoice`.
- `409` `code: "rate_changed"`: `exchange_rate` is no longer the current
  rate. The app offers "تحديث الأسعار بسعر الصرف الجديد" and saves again.
- `422` `code: "invalid_sale"` with these `error_codes`:

| Field | Code | When |
| --- | --- | --- |
| `customer_id` | `customer_required` | `credit` or `partial` without a customer |
| `customer_id` | `customer_not_found` | the customer does not exist |
| `payment.paid_minor` | `paid_invalid` | partial paid ≤ 0 or ≥ the total |
| `lines` | `no_lines` | no lines |
| `lines.{i}.product_id` | `product_not_found` | the product does not exist |
| `lines.{i}.quantity` | `invalid_quantity` | quantity below 1 |
| `lines.{i}.quantity` | `insufficient_stock` | more than the stock now; the message names the stock |
| `lines.{i}.unit_price_minor` | `below_cost` | under the cost (wholesale at `exchange_rate`) without `sell_below_cost` |

`below_cost` messages never include the cost or any figure
("السعر أقل من المسموح"): a Worker may not learn the cost price.

#### `GET /customers/{id}/credit-status?currency=SYP`

For the credit-limit warning (a warning, never a block) when a sale would
add debt. Requires `create_sales_invoice`.

`200`:

```json
{ "currency": "SYP", "has_limit": true, "headroom_minor": 230000, "limit_minor": 5000000 }
```

- `has_limit`: whether the customer has a credit limit in `currency`.
  When `false`, `headroom_minor` is `null`.
- `headroom_minor`: the limit minus the customer's current debt in
  `currency`. Negative when they are already over the limit.
- `limit_minor`: **left out** for users without `view_debts`. A Worker
  sees only that the sale goes over the limit; an Admin also sees the
  limit and by how much.
- `404` if the customer does not exist, `403` without
  `create_sales_invoice`.

### Invoices list, returns and payment corrections (Phase 4b)

All of these require `create_sales_invoice`; returns also need
`create_return`, corrections and the audit history `correct_payment`.

#### `GET /sales-invoices`

Query:

| Param | Example | Notes |
| --- | --- | --- |
| `date` | `2026-12-09` | A day in the warehouse's local time. Sent when `q` is not. |
| `q` | `S-000497` or `ليلى` | Matches the invoice number or the customer name, across **every date** (D8). When set, `date` is left out. |
| `type[]` | `cash`, `credit`, `partial` | Any of them; none = all. |
| `status[]` | `partially_returned`, `returned` | Any of them; none = all. |
| `page` | `1` | 20 per page, newest first. |

A request with neither `date` nor `q` is a `422`. Every user who sells
may list and search every invoice (Workers too, so they can make returns);
a customer's total debt stays behind `view_debts`.

`200`: `{ "data": [sale_invoice_row], "meta": page_meta }`, where:

```json
{
  "id": 497,
  "number": "S-000497",
  "created_at": "2026-12-08T12:00:00Z",
  "currency": "SYP",
  "payment_type": "partial",
  "total_minor": 1170000,
  "return_status": "partially_returned",
  "customer": { "id": 3, "name": "أحمد السيد" }
}
```

`return_status`: `none`, `partially_returned` or `returned` (every unit
of every line came back).

#### `GET /sales-invoices/{id}`

`200`: `{ "data": invoice_details }`; `404` if it does not exist.

```json
{
  "invoice": sale_invoice,
  "line_states": [{ "line_id": 9003, "returned_quantity": 1 }],
  "remaining_debt_minor": 0,
  "returns": [sale_return],
  "corrected": false
}
```

- `invoice` is the invoice as it stands now (after any payment
  correction). Its lines, prices and rate are the original snapshot.
- `line_states` has one entry per line, in the same order. `line_id` is
  what a return names; `returned_quantity` never exceeds the line's
  quantity.
- `remaining_debt_minor`: what this invoice still adds to the customer's
  debt, after returns. Shown to every role.
- `corrected`: whether the payment type was ever corrected.

`sale_return` (amounts in the invoice currency):

```json
{
  "id": 31,
  "number": "R-000031",
  "created_at": "2026-12-09T10:00:00Z",
  "lines": [{ "line_id": 9003, "quantity": 1 }],
  "amount_minor": 585000,
  "debt_reduction_minor": 270000,
  "cash_refund_minor": 315000,
  "created_by_name": "سامر الخطيب"
}
```

`debt_reduction_minor + cash_refund_minor = amount_minor`, or the app
rejects it.

#### `POST /sales-invoices/{id}/returns`

Headers: `Idempotency-Key` (required, one per return screen; same rules as
creating a sale: a saved key answers `200` with the same return).

Body: `{ "lines": [{ "line_id": 9003, "quantity": 1 }] }`.

The server prices the return at the invoice's snapshot unit prices, first
lowers what the invoice still owes (`remaining_debt_minor`, and the
customer's debt with it) and refunds the rest in cash, and puts the
quantities back into stock. The invoice itself is never edited.

Answers:

- `201`/`200`: `{ "data": sale_return, "currency": "SYP" }`.
- `403` without `create_return`; `404` unknown invoice.
- `422` `code: "invalid_return"`, `error_codes`:

| Field | Code | When |
| --- | --- | --- |
| `lines` | `nothing_picked` | no line, or every quantity is 0 |
| `lines.{i}.quantity` | `over_return` | below 1, an unknown line, or more than sold minus already returned (also when another return got there first: the app reloads the invoice) |

#### `POST /sales-invoices/{id}/payment-corrections`

Admin (`correct_payment`). Headers: `Idempotency-Key` (required).

Body:

```json
{ "payment": { "type": "partial", "paid_minor": 500000 }, "reason": "دفع بشيك مرتجع" }
```

Changes how the invoice was paid, never its lines or total, and adjusts
the customer's debt by the difference. The server keeps the before/after
and the reason in the audit history.

Answers:

- `200`: `{ "data": invoice_details }` (as it stands after).
- `403` without `correct_payment`; `404` unknown invoice.
- `422` `code: "invalid_correction"`, `error_codes`:

| Field | Code | When |
| --- | --- | --- |
| `reason` | `reason_required` | blank reason |
| `invoice` | `has_returns` | the invoice already has a return |
| `payment.type` | `unchanged` | the same type (and paid amount) as now |
| `customer_id` | `customer_required` | `credit`/`partial` on a sale without a customer |
| `payment.paid_minor` | `paid_invalid` | partial paid ≤ 0 or ≥ the total |

#### `GET /sales-invoices/{id}/audit`

Admin (`correct_payment`). `200`, oldest first:

```json
{
  "currency": "SYP",
  "data": [
    {
      "at": "2026-12-09T10:00:00Z",
      "by_name": "مدير المستودع",
      "reason": "دفع بشيك مرتجع",
      "before": { "payment_type": "partial", "paid_minor": 900000, "debt_added_minor": 270000 },
      "after": { "payment_type": "credit", "paid_minor": 0, "debt_added_minor": 1170000 }
    }
  ]
}
```
