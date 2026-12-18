# PR 44 golden changes: 79 changed, 3 new, 0 removed

Compared with `main` (49b4edf). Side by side (before left, after right) in `before_after/`; new goldens in `new/`. Each golden is counted once, under its main reason.

Update 2026-12-18 (Saleh's review): no generic "السعر الأول" / "السعر الثاني" anywhere; customer type (طبيب، طالب، صيدلي، مخبر، عموم) instead of a price tier; the price is chosen per line from customer type + main category key.

## 1. Price names by category key on catalog cards and product details (same as the first PR 44 version) (15)

- catalog_admin_dark
- catalog_admin_light
- catalog_cached_light
- catalog_light_text130
- catalog_usd_light
- catalog_worker_dark
- catalog_worker_light
- product_details_admin_dark
- product_details_admin_light
- product_details_admin_light_text130
- product_details_admin_usd_light
- product_details_codes_light
- product_details_low_no_barcode_dark
- product_details_worker_dark
- product_details_worker_light

## 2. Customer type instead of role: new type "مخبر" (chip in the form and the list filter, badge on مختبر النور). Customer details and the delete dialog are back to main: no change (18)

- customer_form_add_admin_dark
- customer_form_add_admin_light
- customer_form_add_admin_light_bottom
- customer_form_add_admin_light_text130
- customer_form_add_worker_dark
- customer_form_add_worker_light
- customer_form_add_worker_light_bottom
- customer_form_edit_admin_light
- customer_form_errors_light
- customers_list_admin_dark
- customers_list_admin_light
- customers_list_empty_admin_light
- customers_list_error_light
- customers_list_loading_light
- customers_list_no_results_light
- customers_list_offline_light
- customers_list_worker_dark
- customers_list_worker_light

## 3. Sale: the invoice-level "فئة السعر" switch is gone; each line shows the name of its price and can switch between its two names (18)

- sale_discard_dialog_dark
- sale_empty_admin_dark
- sale_empty_admin_light
- sale_empty_worker_dark
- sale_empty_worker_light
- sale_lines_admin_dark
- sale_lines_admin_light
- sale_lines_light_text130
- sale_lines_worker_dark
- sale_lines_worker_light
- sale_offline_light
- sale_price_edit_light
- sale_price_forbidden_light
- sale_search_empty_light
- sale_search_light
- sale_stock_error_light
- sale_total_light
- sale_usd_light

## 4. Invoice details and receipts: the invoice-level "فئة السعر" row is gone; invoice details lines show the price name (e.g. "طبيب") (15)

- invoice_details_admin_dark
- invoice_details_admin_light
- invoice_details_paid_after_debt_light
- invoice_details_partial_admin_light
- invoice_details_pending_light
- invoice_details_reissued_settlement_light
- invoice_details_replaced_settlement_light
- invoice_details_worker_dark
- invoice_details_worker_light
- receipt_admin_dark
- receipt_admin_light
- receipt_debt_light
- receipt_partial_totals_light
- receipt_worker_dark
- receipt_worker_light

## 5. "قبل الخصم" / list price removed: v12 sends no real_* to admins (same as the first PR 44 version) (2)

- receipt_totals_admin_light
- sale_admin_override_dark

## 6. Walk-in sales price dental lines on طبيب (walk-in = عموم; dental gives عموم the طبيب price), so totals change in the payment sheet and the walk-in rows of the invoices list (same amounts as the first PR 44 version) (11)

- invoices_list_admin_dark
- invoices_list_admin_light
- invoices_list_worker_dark
- invoices_list_worker_light
- payment_debt_no_customer_light
- payment_error_offline_dark
- payment_full_admin_dark
- payment_full_admin_light
- payment_full_worker_dark
- payment_full_worker_light
- payment_usd_light

## New (3)

- sale_line_price_names_light, sale_line_price_names_dark, sale_line_price_names_end_light: lab customer "مختبر النور للأسنان" with four lines: labs on جملة, dental on طبيب, pharmacy on عموم, and a product whose main category has no key on "سعر 2" (the last-resort fallback). The labs and no-key products exist only in this test (the fake catalog has dental and pharmacy only).

## Notes

- Changed since the first PR 44 version: groups 2, 3 and 4, and the 3 new goldens. Groups 1, 5 and 6 are unchanged from that version.
- The line switch is the existing `SegmentedSwitch` component sized to its two names; the selected name is the price the line is sold at.
- The receipt shows no price name per line (only the invoice-level row was removed). Say if you want the name printed on each receipt line.
