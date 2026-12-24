# Backend handoff: what the app needs from Laravel

> **2026-12-24:** the backend's v14 shipped items 1-6, 8, 10-13 and the first
> half of 7. Item 9 changed: other main categories may exist, with their own
> price labels. What is still open is listed under "Backend follow-ups" in
> `docs/api_contract.md`. The text below is kept as the request that was sent.

Date: 2026-12-22 (item 1 changed: no customer type). App: `main` after PRs
44-52 (v12 Postman collection) and the manual price change.
Flutter work waits on these. Each item: what to change, and the request /
response the app already expects. Full contract: `docs/api_contract.md`
(numbers in brackets are its "Backend follow-ups"). Every response keeps the
envelope `{success, code, message, data}`; errors put `error_code` and
`errors` (field → messages) in `data`.

## 1. Price per line — HIGH [10]

The seller chooses the price of each line by hand. Customers have no type
(dropped 2026-12-22): nothing to build on the customer.

```json
// Invoice item (every invoice / draft response)
{ "id": 34, "product_id": 2, "product_name": "بروفين 400 ملغ (30 حبة)",
  "quantity": 2, "price_tier": "first", "category_key": "pharmacists",
  "adjusted_unit_price": {"usd": 1.13, "syp": 150},
  "adjusted_line_total": {"usd": 2.26, "syp": 300} }
```

- A new line is always `first`, whoever the customer is.
- `PATCH /invoices/{id}/items/{item_id}` `{"price_tier": "first|second"}`
  (draft only, any seller) → whole `Invoice`; the line takes that list price;
  `404 not_found` for an unknown item. Still accepts `{"quantity": n}`.
- `PATCH /invoices/{id}` `{"customer_id": 12}` never changes a line's tier or
  price.
- Send `price_tier` on **every** line at once: the app then shows a switch on
  each line and hides the invoice one. Until then it uses today's
  `PATCH /invoices/{id}` `{"price_tier": "first|second"}`.
- `customer.price_tier`: make it optional. The app always sends `"first"` and
  never shows it. Drop it, and the invoice-level `price_tier`, only after the
  per-line price is live.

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

## 12. Price names on categories [12]

`first_price_label` and `second_price_label` (nullable) on every category
object: inside a product, on its `parent`, and in `GET /categories?tree=1`.
The app shows them as sent and uses its built-in names when they are missing.

```json
{ "id": 9, "key": null, "name": "...", "first_price_label": null, "second_price_label": null,
  "parent": { "id": 3, "key": "dental", "name": "...",
              "first_price_label": "طبيب", "second_price_label": "طالب" } }
```

## 13. Up to 6 photos per product [13]

`POST /products` takes `images[]` (multipart, at most 6, the main one first);
the product answers with all of them. `image_url` stays the main one.

```json
{ "id": 4, "image_url": "https://.../1.jpg",
  "images": [ { "id": 11, "url": "https://.../1.jpg", "sort_order": 0, "is_primary": true },
              { "id": 12, "url": "https://.../2.jpg", "sort_order": 1, "is_primary": false } ] }
```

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
