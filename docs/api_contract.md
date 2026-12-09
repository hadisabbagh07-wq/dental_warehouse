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

## Endpoints

### Objects

`user`:

```json
{
  "id": 12,
  "name": "سامر الخطيب",
  "email": "worker@demo.local",
  "role": "worker",
  "permissions": ["create_sales_invoice", "manage_customers"]
}
```

- `role`: `worker` or `admin`. Any other value is rejected by the app.
- `permissions`: the server's list wins. Unknown names are ignored, so the
  server can add permissions before the app knows them. If the list is
  missing, the app uses the role's defaults (worker:
  `create_sales_invoice`, `manage_customers`; admin: all).
- Permission names: `view_wholesale_price`, `manage_products`,
  `create_sales_invoice`, `create_purchase_invoice`, `manage_customers`,
  `edit_credit_limit`, `view_debts`, `delete_customer`, `record_payment`,
  `sell_below_cost`.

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
open debts is refused with `409` (to be detailed with debts in Phase 3).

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

- `barcode`: `null` for products without a manufacturer barcode.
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

### Exchange rate

#### `GET /exchange-rate`

Bearer token. `200`: `{ "syp_per_usd": 13000, "updated_at": "2026-12-09T08:00:00Z" }`.
`syp_per_usd` is a positive integer set by the Super Admin. SYP prices are
`USD × rate`, rounded half away from zero to 1 SYP, only on the device.
A rate of 0 or below is rejected; the app then shows USD prices.
