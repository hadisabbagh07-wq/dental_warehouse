# PR 65 golden changes: 15 changed, 4 removed, 0 new

In `before_after/` the left half is before, the right half after.

Changed, all for one reason: the "فئة السعر" switch above the lines is gone
and each line has its own switch (it was a plain name). Lines move up. No
amount changes.

- sale_lines_worker_light, sale_lines_worker_dark, sale_lines_admin_light,
  sale_lines_admin_dark, sale_lines_light_text130
- sale_total_light, sale_usd_light, sale_offline_light
- sale_price_edit_light, sale_price_forbidden_light, sale_admin_override_dark
- sale_stock_error_light, sale_discard_dialog_dark
- sale_large_discount_light, sale_large_discount_dark

Removed (copies in `removed/`), they only showed the deleted switch:

- sale_invoice_price_mixed_light, sale_invoice_price_mixed_dark,
  sale_invoice_price_mixed_light_text130, sale_invoice_price_second_light

`sale_line_price_names_*` already showed the switch on each line and did not
change.
