# ADR-0005: Align the app with the Laravel API (server computes all money)

- Status: accepted (Saleh, 2026-12-13, with answers to the 17 plan questions)
- Date: 2026-12-13
- Supersedes: the money rules of CLAUDE.md v2 §1/§5 (app-side invoice,
  return and correction maths), the Phase 6 plan "Move money math to the
  server" (never approved), and the endpoint list in `docs/api_contract.md`
  before this date.

## Context

The Laravel backend now exists. Its Postman collection
("Medical Warehouse API Copy 2", 2026-12-11) is the source of truth for
paths, field names, request bodies and responses. The app was built against
an invented contract: integer minor units, `/sales-invoices`, three price
tiers (`wholesale`, `retail`, `student`), customer types, credit limits,
app-side `InvoiceCalculator` / `ReturnCalculator` / `PaymentCorrection`,
and internal `DW-` labels. None of that matches the backend.

Only the Flutter app changes now. Where the backend answers differently
from what the app should finally do, the app shows a clear message until
Laravel changes.

## Decisions

### Envelope and errors

1. Every response is `BaseResponse<T> { success, code, message, data }`
   (`genericArgumentFactories`). Paged lists are
   `PageData<T> { items, pagination { currentPage, lastPage, perPage, total } }`.
2. One helper turns a `BaseResponse<T>` into `ApiResult<T>`. `ErrorHandler`
   reads non-2xx bodies in the same envelope: the `ApiErrorType` comes from
   the HTTP status, `message` from `message`, `ApiError.code` from
   `data.error_code`, `fieldErrors` from `data.errors`. Bodies are never
   logged.
3. `401` with `error_code = invalid_credentials` on `POST /auth/login` means
   wrong email or password. Only `unauthenticated` (401 anywhere else) signs
   the user out.
4. No automatic retry of any POST/PUT/PATCH/DELETE: the collection shows no
   `Idempotency-Key` support. GET keeps the existing timeout / connection /
   5xx retry.

### Models

5. Every request and response model is `@JsonSerializable(fieldRename:
   FieldRename.snake)`, immutable (final fields, const constructors), with
   `@JsonEnum` values spelled exactly as Laravel sends them. Dart field names
   are the camelCase of the Laravel keys. `freezed` stays for Cubit states
   only.
6. Every amount is `MoneyPair { usd, syp }`, exactly as the server sends it.
   The app parses and formats money; it never adds, multiplies, converts or
   rounds it. Fakes (dev and tests only) may compute; `main_prod.dart` never
   imports a `fake_*` file (checked by `tool/prod_import_audit.dart`).
7. Cost price (`prices.cost`, sent to admins by `GET /products/{id}`) is
   never read, shown or cached, for any role.

### Roles and permissions

8. Roles are `super_admin | admin | worker` (+ `roleLabel`). The app derives
   every permission from the role in one place (`core/logic/business/
   permissions/`); there is no server permission list.
9. `super_admin` uses the web dashboard only. After a login with that role
   the app calls `POST /auth/logout`, stores nothing and shows
   "هذا الحساب مخصص للوحة التحكم".
10. Where the app allows an action that Laravel still forbids (`403
    forbidden`), the app keeps the action and shows a specific message:
    price edit "تعديل السعر غير متاح لحسابك حالياً"; item return
    "الإرجاع غير متاح لحسابك حالياً"; customer edit "تعديل الزبون غير متاح
    لحسابك حالياً"; draft cancel "إلغاء الفاتورة غير متاح لحسابك حالياً";
    another worker's invoice "هذه الفاتورة لبائع آخر".

### Price groups

11. Two main groups: `dental` shows student + doctor prices; `pharmacy`
    shows pharmacist + public prices. The group comes from
    `category.price_group` when the backend sends it; until then from a map
    of MAIN category ids in `core/constants/design/k_price_groups.dart`
    (Saleh fills it). An unknown group shows all four prices.
12. The price a customer pays is one pure function (display only):
    dental: student → student, doctor → doctor, pharmacist and public →
    doctor; pharmacy: pharmacist → pharmacist, public → public, student and
    doctor → public. Invoice prices always come from the server.

### Flows

13. Sales use the server draft: `POST /invoices/draft`, item add / change /
    remove, `PATCH` price tier, `PUT /prices`, `POST /finalize`,
    `POST /cancel`. The tier defaults to the customer's role. The app keeps
    only the draft id on the device; the sale screen renders server totals
    only; offline disables editing.
14. Workers list only their own invoices; admins list all. A search screen
    (invoice number or customer name) opens from "مرتجع" and "تسديد دين" for
    both roles.
15. Returns: one `POST /invoices/{id}/items/{item}/return` per tapped item,
    then `POST /invoices/{id}/reissue` with the settlement. The old invoice
    shows as `replaced`; the app opens the new one.
16. Debts: "تسديد دين" uses `POST /invoices/{id}/payments`; the invoice keeps
    its number. `/settle` is not used for now. Admins see
    `GET /customers/{id}/account` on customer details.
17. Product lookup: `GET /products/barcode/{code}` (barcode or product code,
    URL-encoded) and `POST /products/identify` (photo). The app's `DW-`
    label rule is dropped.

### Removed from the app

Invoice, return and payment-correction calculators; payment corrections and
the audit log; app-side exchange-rate conversion and `Money` arithmetic;
credit limit and credit status; cost card; brand; unit; `phone2`; customer
types; `DW-` internal codes; the Hive sale draft (only the draft id stays).

### Answers to the plan questions (2026-12-13)

- Display: USD with 2 decimals, SYP with no decimals (formatting only).
- Remove a draft line: `DELETE /invoices/{id}/items/{item}` (to confirm with
  the backend).
- Price edit: `PUT /invoices/{id}/prices`, per unit, in the chosen currency.
- Returns: the server reduces debt first; the app shows the settlement from
  `GET /invoices/{id}/returns`; `settlement.refund` is its own type.
- Identify: `matches` only; no match → "لم نتعرّف على المنتج" + "بحث بالاسم".
- Manufacturer filter options come from the cached catalog.
- Inactive products are hidden from the catalog and the sale.
- Enums with fallbacks: `payment.status` (unpaid | partial | paid, else
  `summary`), `payment_method` (cash | bank_transfer, the app sends it),
  `reissue.reason` (return | settlement, else `reason_label`).
- Product create/update, purchases and stock adjustments are dashboard-only.
- Draft customer change: `PATCH /invoices/{id} {customer_id}`; the tier
  follows the new role unless the user changed it by hand.
- Invoices list: newest first, optional `date_from` / `date_to`.

## Consequences

- Goldens of the catalog, product details, customers, sale, payment,
  receipt, invoices and returns screens change. Each PR shows Saleh
  before/after images before any golden is updated.
- The test-count floor goes down in the PRs that delete calculators and
  their tests; each PR states the old and new floor.
- Questions the collection does not answer are listed in the PR plan; the
  app does not guess them.
