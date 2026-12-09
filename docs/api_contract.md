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
