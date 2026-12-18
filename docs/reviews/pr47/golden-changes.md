# PR 47 golden changes: 12 changed, 5 new, 3 removed

Compared with PR 45 (`claude/project-thread-u2isek`, ef4b96b). Side by side (before left, after right) in `before_after/`; new goldens in `new/`; removed goldens in `removed/`; `overview.png` shows finalize, the debt customer picker, the 25% warning and search online/offline.

## 1. Finalize: only "مدفوعة" / "دين", methods نقداً / بطاقة / تحويل بنكي (8)

"جزئي" and the paid amount field are gone; "كامل" is now "مدفوعة"; the card method is added. The due date shows only for debt.

- payment_full_admin_light, payment_full_admin_dark
- payment_full_worker_light, payment_full_worker_dark
- payment_usd_light
- payment_debt_light
- payment_debt_no_customer_light (choosing دين on a walk-in sale opens the customer picker; this golden shows the message after the picker is closed)
- payment_error_offline_dark

## 2. Receipt: the sample sale is now a debt sale instead of a partial one (4)

The receipt goldens used a partial payment, which no longer exists. They now show a debt sale (paid $0.00, remaining $126.00, debt in USD as the server sends it).

- receipt_admin_light, receipt_admin_dark
- receipt_worker_light, receipt_worker_dark

## New (5)

- payment_debt_picker_light: دين on a walk-in sale opens the customer picker
- sale_large_discount_light, sale_large_discount_dark: "خصم كبير" dialog (admin, price more than 25% below the line's list price), "تأكيد السعر" / "تعديل"
- sale_search_uncached_light: `/products/search` result for a product not in the cached catalog (generic "سعر 1", since v12 search sends no category)
- sale_search_offline_light: offline search from the cached catalog, with the offline banner and category names

## Removed (3)

- payment_partial_light, payment_partial_error_dark, receipt_partial_totals_light (partial payment removed)
