# PR 48 golden changes: 11 changed, 8 new, 0 removed

Compared with `main` after PR 47 (d63efd7). Side by side (before left, after right) in `before_after/`; new goldens in `new/`; `overview.png` shows invoice details, the payment status screen ("مدفوعة" and "دين" with their confirm dialogs) and "تسديد دين".

## 1. Invoice details, admin: new "تغيير حالة الدفع" button (5)

Shown to admins on final invoices (not while a return waits for its reissue). Workers never see it (unchanged worker goldens).

- invoice_details_admin_light, invoice_details_admin_dark
- invoice_details_partial_admin_light
- invoice_details_paid_after_debt_light
- invoice_details_reissued_light

## 2. "تسديد دين": the card method is added (نقداً / بطاقة / تحويل بنكي) (6)

v12 payment methods are cash, card and bank_transfer; the debt payment form only offered cash and bank transfer.

- debt_pay_light, debt_pay_dark
- debt_pay_part_light, debt_pay_full_light, debt_pay_overpay_light, debt_pay_forbidden_light

## New (8): payment status screen (`PATCH /invoices/{id}/payment-status`)

- payment_status_paid_light, payment_status_paid_dark: "مدفوعة" records the whole due amount (server value), currency, method, optional note
- payment_status_paid_confirm_light: confirm dialog with the exact due amount
- payment_status_debt_light, payment_status_debt_dark: "دين" voids what was paid on this invoice, optional reason
- payment_status_debt_confirm_light: confirm dialog with the exact paid amount
- payment_status_already_paid_light: a paid invoice cannot be marked paid again
- payment_status_error_light: the server's 422 message shown as is
