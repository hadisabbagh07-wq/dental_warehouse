# PR 48 golden changes: 11 changed, 10 new

Compared with PR 47 (`claude/project-thread-u2isek-pr47`, f62774c). Side by side (before left, after right) in `before_after/`; new goldens in `new/`.

## 1. Invoice details (admin): new "حالة الدفع" button (5)

Admins see "حالة الدفع" on a final invoice that has something due or something paid, under "تسديد دين". Workers never see it. Not shown while a return waits for its reissue (same rule as "تسديد دين").

- invoice_details_admin_light, invoice_details_admin_dark
- invoice_details_partial_admin_light
- invoice_details_paid_after_debt_light
- invoice_details_reissued_light

## 2. "تسديد دين": the card method is added (6)

The payment method switch now offers نقداً / بطاقة / تحويل بنكي, the v12 methods, like finalize. It is one shared widget now.

- debt_pay_light, debt_pay_dark
- debt_pay_part_light, debt_pay_full_light
- debt_pay_overpay_light, debt_pay_forbidden_light

## New (10)

- payment_status_paid_light, payment_status_paid_dark: a debt (500), "مدفوعة": currency, method, optional note, the exact remaining from the server
- payment_status_paid_confirm_light: confirm in dollars by card, "تسجيل دفعة $76.00؟"
- payment_status_both_light, payment_status_both_light_text130: a partly paid invoice (498) offers both "مدفوعة" and "دين"
- payment_status_unpaid_light, payment_status_unpaid_dark: a paid invoice (502), "دين" with an optional reason
- payment_status_unpaid_confirm_light: "إلغاء دفعات بقيمة 494,000 ل.س؟" (danger button)
- payment_status_error_light: a `422` shows the server's message as is
- invoice_details_after_status_paid_light: the invoice page after "مدفوعة"
