# PR 51 golden changes: 0 changed, 8 new

Compared with PR 50 (0614ff9). No existing golden changes. New goldens in `new/`.

## New (8)

- new_purchase_empty_light, new_purchase_empty_dark: the empty form; date "اليوم" (the server's default), currency follows the app, "تحديث سعر التكلفة للمنتجات" on by default
- new_purchase_search_light: search results (name, product code, stock now); tapping one adds a line
- new_purchase_line_light, new_purchase_line_dark: a product line in pounds: quantity, unit cost, new prices named by the product's category ("سعر الطبيب الجديد (اختياري)")
- new_purchase_errors_light: what is missing on save (supplier; lines)
- new_purchase_unknown_barcode_light: a code the search does not know, added by barcode; the server's 404 message on that line
- new_purchase_light_text130: a line at 1.3x text
