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

None yet. Phase 2 adds authentication and products.
