# API contract (Laravel)

The endpoints the app expects. The app is built against fake repositories
first; each endpoint is added here, in the same pull request, before the API
repository that calls it. The backend is aligned to this file.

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

| Status | Meaning | App failure |
| --- | --- | --- |
| 401 | Missing or expired token | `UnauthorizedFailure` (app signs out) |
| 403 | Role lacks the permission | `PermissionFailure` |
| 404 | Resource not found | `NotFoundFailure` |
| 422 | Validation error | `ValidationFailure(fieldErrors)` |
| 5xx, timeout, no network | Server or connection problem | `NetworkFailure` / `UnknownFailure` |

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
