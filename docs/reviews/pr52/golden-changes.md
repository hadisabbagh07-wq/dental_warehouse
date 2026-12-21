# PR 52 golden changes: 1 changed, 1 new

Compared with PR 51 (851c5e6). Side by side (before left, after right) in `before_after/`; new golden in `new/`.

## Add product: the photo field (1)

"صورة المنتج (اختياري)" with "إضافة صورة" sits between the low-stock alert and the description. The used-code image now scrolls to the code field so its message stays in view.

- product_form_code_used_light

## New (1)

- product_form_photo_light: a chosen photo (preview), "تغيير الصورة" and "حذف الصورة"

## Review fix (Saleh, 2026-12-21): counts start empty (2)

"الكمية الأولية (اختياري)" and "حد تنبيه المخزون (اختياري)" start empty, with no "0" hint. Empty is not sent (`initial_stock` / `min_stock_alert` take the server default). Before (approved image, left) and after (right):

- product_form_code_used_light_empty_counts, product_form_photo_light_empty_counts
