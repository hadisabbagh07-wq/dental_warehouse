# ADR-0010: Drafts are not invoices (v17)

- Status: accepted (Saleh, 2026-12-31)
- Date: 2026-12-31
- Changes: ADR-0008 decision 5 (the seller's drafts list).

## Context

Backend v17 stops treating a draft as an invoice and a draft's reservation as
a stock movement. The app had a "المسودات" screen on the invoices tab, and
cancelled drafts showed in the invoices list as "ملغاة".

## Decisions

1. **No drafts screen.** Its route, cubit and widgets are removed.
2. **Lists show only what was final once** (`InvoiceModel.isInvoice`). The app
   checks this itself too, so an older server shows the same list. A cancelled
   final invoice is still an invoice.
3. **One way back to an unfinished sale:** the new-sale screen offers
   "متابعة الفاتورة المفتوحة" and "إلغاؤها" before anything else.
   - The draft kept on the device comes first, then the one the server has for
     this seller (`SaleDraftRepo.openDraft`), so a sale started on another
     phone is found.
   - A draft without products is opened as the new sale, without asking.
   - The catalog's bar opens the sale without asking: the seller tapped that
     sale. Adding from the catalog never joins a sale the device does not know.
   - When only the search for an open sale fails (not the connection), a new
     sale opens: selling must go on.

## Consequences

- The app has no stock history screen, so nothing changes there.
- Opening the sale costs one more request when the device keeps no draft.
