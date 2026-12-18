# PR 45 golden changes: 18 changed, 0 new, 2 removed

Compared with `main` (3d480df, PR 44 merged). Side by side (before left, after right) in `before_after/`; removed goldens in `removed/`; `overview.png` shows the four main screens.

Every change is a worker no longer seeing an admin action (role table in CLAUDE.md §1). Admin goldens are unchanged.

## 1. Invoice details, worker: no "إرجاع مواد", no "تسديد دين" (3)

- invoice_details_worker_light
- invoice_details_worker_dark
- invoice_details_scale_1_3

## 2. Customer details, worker: no "تعديل" (2)

- customer_details_worker_light
- customer_details_worker_dark

## 3. Sale, worker: unit price shown without the edit pencil (not tappable), and no "فاتورة جديدة" icon in the app bar (cancelling a draft is admin only) (10)

- sale_lines_worker_light
- sale_lines_worker_dark
- sale_lines_light_text130
- sale_line_price_names_light
- sale_line_price_names_dark
- sale_line_price_names_end_light
- sale_offline_light
- sale_stock_error_light
- sale_total_light
- sale_usd_light

## 4. Payment sheet, worker: only the "فاتورة جديدة" icon behind the sheet is gone (3)

- payment_full_worker_light
- payment_full_worker_dark
- payment_usd_light

## Removed (2): screens a worker can no longer reach

- debt_pay_worker_light: a worker paying a debt. The route now sends a worker home.
- customer_account_forbidden_light: a worker's link to a customer account answered 403. The route guard now sends a worker home before any request.

## Kept, now driven by an admin with a scripted 403 (byte-identical)

- sale_price_forbidden_light, return_forbidden_light, debt_pay_forbidden_light, sale_discard_dialog_dark.
