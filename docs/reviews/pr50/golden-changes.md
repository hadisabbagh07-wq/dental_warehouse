# PR 50 golden changes: 3 changed, 8 new

Compared with PR 49 (2e09351). Side by side (before left, after right) in `before_after/`; new goldens in `new/`.

## Home (admin): "فواتير الشراء" (3)

The admin quick action "فاتورة شراء جديدة" becomes "فواتير الشراء" and opens the purchases list (the new purchase starts from the list's button). The shorter label fits next to "فاتورة مبيع جديدة" on one row.

- home_admin_light, home_admin_dark, home_admin_light_text130

## New (8)

- purchases_list_light, purchases_list_dark: newest first; supplier, number, date, status badge (مُدخلة للمستودع / ملغاة), line count and total quantity, supplier invoice number; no amounts
- purchases_no_results_light: a search that finds nothing offers "مسح البحث"
- purchase_details_light, purchase_details_dark: purchase info, lines with quantity and stock now, the note "التكاليف لا تظهر في التطبيق."
- purchase_details_cancelled_light: a cancelled purchase
- purchases_list_light_text130, purchase_details_light_text130: at 1.3x text
