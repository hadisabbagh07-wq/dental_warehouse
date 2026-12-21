# Backend handoff: what the app needs from Laravel

Date: 2026-12-21. App: `main` after PRs 44-52 (v12 Postman collection).
Flutter work waits on these. Each item: what to change, and the request /
response the app already expects. Full contract: `docs/api_contract.md`
(numbers in brackets are its "Backend follow-ups"). Every response keeps the
envelope `{success, code, message, data}`; errors put `error_code` and
`errors` (field → messages) in `data`.

## 1. Customer type and per-line price — HIGH [10]

Customers get a `type`; each invoice line carries its own price tier.

```json
// Customer (GET/POST/PUT /customers): no price_tier
{ "id": 11, "name": "د. ياسر عبد الله", "shop_name": "صيدلية الحياة",
  "type": "pharmacist", "type_label": "صيدلي", "phone": "0944999888",
  "address": "دمشق - المالكي", "notes": null, "created_at": "..." }
// POST /customers, PUT /customers/{id}
{ "name": "...", "type": "doctor|student|pharmacist|lab|public",
  "shop_name": "...", "phone": "...", "address": "...", "notes": "..." }
// bad type → 422 validation_failed, errors.type
// GET /customers?type=doctor filters
```

```json
// Invoice item (every invoice / draft response)
{ "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
  "quantity": 2, "price_tier": "first", "category_key": "pharmacists",
  "adjusted_unit_price": {"usd": 1.13, "syp": 150},
  "adjusted_line_total": {"usd": 2.26, "syp": 300} }
```

- Default tier of a new line, from customer type and main key: human → doctor
  `first`, else `second`; dental → student `second`, else `first`; labs →
  lab `first`, else `second`; pharmacists / braces / medical_devices →
  pharmacist `first`, else `second`; null or unknown key → `second`. Walk-in
  = `public`.
- `PATCH /invoices/{id}/items/{item_id}` `{"price_tier": "first|second"}`
  (draft only, any seller) → whole `Invoice`; the line takes that list price;
  `404 not_found` for an unknown item. Still accepts `{"quantity": n}`.
- `PATCH /invoices/{id}` `{"customer_id": 12}` re-prices lines still on their
  default list price; lines switched or edited by hand keep theirs.
- Drop the invoice-level `price_tier` (draft open, `PATCH /invoices/{id}`,
  invoice JSON).

## 2. Drafts: seller cancels, drafts expire — HIGH [1]

- The seller (worker) cancels their own draft: `POST /invoices/{id}/cancel`
  → `200` with the cancelled `Invoice`; stock released. Another seller's draft: `403 forbidden`.
- Drafts expire after `DRAFT_TTL_MINUTES`; stock released. Drafts carry
  `"expires_at": "2026-12-21T10:30:00Z"`.
- Any call on an expired or missing draft: `404`, `error_code:
  draft_not_found`, message "انتهت مدة الفاتورة المسودة، افتح فاتورة جديدة.".
- `GET /invoices?status=draft` → the seller's own open drafts
  (`PageData<Invoice>`).

## 3. Paid SYP stays as paid [4]

After an edit, `paid.syp` must stay the SYP actually received (`7710`, not
`7716.55`); `due` follows from it. SYP amounts are whole numbers.

```json
"paid": {"usd": 57.86, "syp": 7710}, "due": {"usd": 0, "syp": 0}
```

## 4. SYP product prices rounded to 10 [5]

Every product price in SYP ends in 0 (product 15: `665` → `670`).

```json
"prices": { "first": {"usd": 5, "syp": 670}, "second": {"usd": 4.5, "syp": 600} }
```

## 5. Purchase costs hidden from admin [2]

`GET /purchases`, `GET /purchases/{id}` and the `POST /purchases` answer omit
`total`, `items[].unit_cost` and `items[].line_total` for `admin`
(super_admin only). Admin keeps sending `unit_cost` on `POST /purchases`.

```json
{ "id": 1, "purchase_number": "PUR-202612-00001", "status": "finalized",
  "supplier_name": "...", "items_count": 2, "total_quantity": 110,
  "items": [ { "product_id": 1, "quantity": 100, "stock_quantity_now": 140 } ] }
```

## 6. No partial payment [3]

`POST /invoices/{id}/finalize` accepts `payment_mode: full | debt` only;
`partial` or `paid_amount` → `422 validation_failed` on `payment_mode`.

```json
{ "payment_mode": "full|debt", "payment_currency": "usd|syp",
  "payment_method": "cash|card|bank_transfer", "customer_id": 12 }
```

## 7. A debt needs a customer [11]

- Finalize with `payment_mode: debt` and no customer → `422`,
  `error_code: customer_required`.
- `PATCH /invoices/{id}/payment-status` `{"payment_status": "unpaid"}` on an
  invoice with no customer (walk-in) → `422 customer_required`.

## 8. Admin can't cancel a final invoice [6]

Cancelling a `finalized` invoice is super_admin only: admin → `403
forbidden`. Admin still cancels drafts.

## 9. Fixed main categories [7]

Only the six main categories exist, each with its `key`: `human | labs |
dental | pharmacists | braces | medical_devices`. Creating another main
category is refused; subcategories keep `key: null` and a `parent`.

```json
{ "id": 4, "name": "...", "key": null, "parent": { "id": 1, "key": "dental" } }
```

## 10. Main category key on lines and search [8]

`items[].category_key` on invoice lines (item 1) and `category_key` on each
`GET /products/search` result, so both are named without the device cache.

```json
{ "id": 2, "name": "...", "product_code": "MED-002", "category_key": "pharmacists",
  "price": {"tier": "first", "tier_label": "...", "usd": 1.13, "syp": 150},
  "stock_quantity": 40 }
```

## 11. USD with 2 decimals [9] (low)

Invoice and payment USD amounts rounded to 2 decimals (`57.8556` →
`57.86`). The app already shows 2.

## Also open (to confirm)

- `DELETE /invoices/{id}/items/{item_id}` (remove a draft line) is not in the
  collection; the app uses it. Answer: the whole `Invoice`.
- `PATCH /invoices/{id}` `{"customer_id": null}` takes the customer off a
  draft.
- `Idempotency-Key` header on money POSTs (finalize, payments, payment
  status, returns, reissue, purchases). Until then the app never retries
  POST / PUT / PATCH / DELETE.
- A distinct `error_code` for the shared-payment `422` on payment status and
  for `return_window_closed` (today both are `validation_failed`).
