# PR 44 golden changes: 77 changed, 0 new, 0 removed

Side by side (before left, after right) in `before_after/`. Each golden is counted once, under its main reason.

## Price names by category key (catalog cards, product details) (15)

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

## Customer price_tier instead of role (badge, list chips, form field "فئة السعر") (24)

- customer_delete_dialog_dark
- customer_delete_dialog_light
- customer_details_admin_dark
- customer_details_admin_light
- customer_details_worker_dark
- customer_details_worker_light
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

## Invoice tier shown with the generic names "السعر الأول" / "السعر الثاني" (sale tier switch, receipts, invoice details) (25)

- invoice_details_reissued_settlement_light
- invoice_details_replaced_settlement_light
- receipt_admin_dark
- receipt_admin_light
- receipt_debt_light
- receipt_partial_totals_light
- receipt_worker_dark
- receipt_worker_light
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
- sale_usd_light

## "قبل الخصم" / list price removed: the server no longer sends real_* to admins (2)

- receipt_totals_admin_light
- sale_admin_override_dark

## Walk-in sale now uses the first price, so amounts change (payment sheet totals, the walk-in row in invoices lists) (11)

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

## Notes

- sale_admin_override_dark: the edited line loses "سعر معدّل" and the struck-through list price, because v12 sends only adjusted_* prices to admins.
- sale_search_light: the walk-in tier is now the first price, so results show the طبيب price.
