# PR 51 golden changes: 0 changed, 9 new

Compared with PR 50 (0614ff9). No existing golden changes. New goldens in `new/`.

## Review fix (Saleh, 2026-12-21)

The optional "سعر … الجديد (اختياري)" fields start empty, with no "0" hint. Empty is not sent (the price stays); a typed 0 shows "أدخل سعراً أكبر من صفر". Before (left) and after (right) of the 4 images that show an empty optional price are in `before_after/`: new_purchase_line_light, new_purchase_line_dark, new_purchase_unknown_barcode_light, new_purchase_light_text130. New image: new_purchase_price_zero_light.

## New (9)

- new_purchase_empty_light, new_purchase_empty_dark: the empty form; date "اليوم" (the server's default), currency follows the app, "تحديث سعر التكلفة للمنتجات" on by default
- new_purchase_search_light: search results (name, product code, stock now); tapping one adds a line
- new_purchase_line_light, new_purchase_line_dark: a product line in pounds: quantity, unit cost, new prices named by the product's category ("سعر الطبيب الجديد (اختياري)")
- new_purchase_errors_light: what is missing on save (supplier; lines)
- new_purchase_unknown_barcode_light: a code the search does not know, added by barcode; the server's 404 message on that line
- new_purchase_light_text130: a line at 1.3x text
- new_purchase_price_zero_light: a new price typed as 0 is refused before sending
