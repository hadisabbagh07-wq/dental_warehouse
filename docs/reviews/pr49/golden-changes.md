# PR 49 golden changes: 2 changed, 7 new

Compared with main (9c2faba, after PR 48). Side by side (before left, after right) in `before_after/`; new goldens in `new/`.

## Catalog (admin): "إضافة منتج" action (2)

Admins get an add button (icon, tooltip "إضافة منتج") in the catalog app bar, before the currency toggle. Workers do not see it, and `/products/new` sends them home.

- catalog_admin_light, catalog_admin_dark

## New (7)

- product_form_empty_light, product_form_empty_dark: the empty form; the two sale prices wait for a category ("اختر التصنيف أولاً لإدخال سعري البيع."); the cost note "يُرسل مرة واحدة إلى الخادم ولا يظهر في التطبيق بعد الحفظ."
- product_form_dental_light, product_form_dental_dark: a dental product (subcategory حشوات وكومبوزيت) in pounds; prices named "سعر الطبيب" / "سعر الطالب"
- product_form_errors_light: what is missing on save (name, category, cost)
- product_form_code_used_light: a used product code shows the server's message under the field
- product_form_light_text130: the form at 1.3x text
