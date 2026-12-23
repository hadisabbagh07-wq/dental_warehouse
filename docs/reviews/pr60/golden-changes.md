# PR 60 golden changes: 11 changed, 5 new

Compared with PR 59. In `before_after/` the left half is before, the right
half after.

Changed (all for the same reason: each card has a "+" at its bottom end, on
the row of the stock badge, so a card is about 22 px taller):

- catalog_worker_light, catalog_worker_dark, catalog_admin_light,
  catalog_admin_dark, catalog_usd_light, catalog_pharmacy_light,
  catalog_filtered_light, catalog_unreadable_light,
  catalog_server_price_names_light, catalog_text_scale_1_3
- catalog_offline_light: the "+" is disabled

New:

- catalog_cart_light, catalog_cart_dark: two products on the invoice, with
  the stepper and the invoice bar
- catalog_cart_added_light: "أُضيف: ..." just after a product joined
- catalog_cart_offline_light: no connection, the invoice cannot change
- catalog_cart_text_scale_1_3
