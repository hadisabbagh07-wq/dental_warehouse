# PR 55 golden changes: 42 changed, 4 new, 0 removed

Compared with main (5990e31). Side by side (before left, after right) in
`before_after/`; new goldens in `new/`.

## Customers list: type chips and badges removed (9)

- customers_list_admin_dark
- customers_list_admin_light
- customers_list_empty_admin_light
- customers_list_error_light
- customers_list_loading_light
- customers_list_no_results_light
- customers_list_offline_light
- customers_list_worker_dark
- customers_list_worker_light

## Customer details: type badge removed (6)

- customer_delete_dialog_dark
- customer_delete_dialog_light
- customer_details_admin_dark
- customer_details_admin_light
- customer_details_worker_dark
- customer_details_worker_light

## Customer form: "نوع الزبون" removed (9)

- customer_form_add_admin_dark
- customer_form_add_admin_light
- customer_form_add_admin_light_bottom
- customer_form_add_admin_light_text130
- customer_form_add_worker_dark
- customer_form_add_worker_light
- customer_form_add_worker_light_bottom
- customer_form_edit_admin_light
- customer_form_errors_light

## Per-line server: labs lines are طبيب / عموم, new lines start on the first price, the dental line is switched to طالب (3)

- sale_line_price_names_dark
- sale_line_price_names_end_light
- sale_line_price_names_light

## v12 server: one "فئة السعر" switch above the lines, each line shows its price name as text (15)

- sale_admin_override_dark
- sale_discard_dialog_dark
- sale_large_discount_dark
- sale_large_discount_light
- sale_lines_admin_dark
- sale_lines_admin_light
- sale_lines_light_text130
- sale_lines_worker_dark
- sale_lines_worker_light
- sale_offline_light
- sale_price_edit_light
- sale_price_forbidden_light
- sale_stock_error_light
- sale_total_light
- sale_usd_light

## New (4): the v12 server

- sale_invoice_price_mixed_light, _dark, _light_text130: lines of several categories, the switch joins their names
- sale_invoice_price_second_light: the invoice switched to طالب
