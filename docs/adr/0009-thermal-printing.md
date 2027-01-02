# ADR-0009: Thermal printing with our own encoder and Android channel

- Status: accepted (plan approved by Saleh 2026-12-25)
- Date: 2026-12-25

## Context

The counter has an Xprinter XP-Q838L: 80 mm, ESC/POS, USB only. A Bluetooth
or Wi-Fi/LAN model may follow. The app must support USB, classic Bluetooth
(SPP), network and a PDF fallback, chosen per device, with a separate Arabic
message for each failure. CLAUDE.md named `print_bluetooth_thermal` and
`esc_pos_utils_plus` for this.

## Decisions

1. **One interface.** The app prints through `InvoicePrinter` only
   (`core/services/printing/`). It takes a `PrintJob` (the server's data) and
   answers a `PrintResult`; it never throws. Each printer type is one class
   and one registration in `setupDI()`.
2. **Our own encoder.** `EscPosEncoder` and `MonoBitmap`
   (`core/logic/business/printing/`) are pure Dart. The app needs five
   commands: `ESC @`, `GS v 0`, `ESC d`, `GS V`, `ESC p`. `esc_pos_utils_plus`
   2.0.4 has had no release since 2024-09 and adds five blank lines before
   every cut.
3. **Images, not text.** Arabic prints as a 1-bit image in bands of 256 rows.
   Epson marks `GS v 0` obsolete for its new models; the encoder is the one
   place to change if a printer drops it.
4. **Our own Android channel for USB and Bluetooth.**
   `print_bluetooth_thermal` 1.2.5 adds a line feed before every write (gaps
   between bands), writes on the UI thread and reports every failure as
   `false`. `flutter_usb_printer` 0.3.2 is GPL-3.0. `usb_serial` is for serial
   chips. `flutter_thermal_printer` 3.0.0 speaks BLE, not SPP.
   `unified_esc_pos_printer` 3.4.0 is the fallback if the channel becomes a
   burden; it reports no paper or cover status.
   The channel only moves bytes: it opens the printer, writes, reads and
   closes. What the bytes mean, and which message a failure gets, is Dart and
   tested. Transfers run on a worker thread while the app is on screen, with
   no service: MIUI may stop background work in the middle of a receipt.
   The manifest names USB printers (class 7), so Android offers "always use
   for this device" when the cable goes in; when it did not, the app asks
   before printing. The printer is remembered by vendor and product id.
5. **Network** uses `Socket` from `dart:io`, port 9100.
6. **Packages to add with the PRs that use them:** `qr` 3.0.3 (removed on
   2027-01-02 with the QR code), `pdf` 3.14.0 and `printing` 6.0.0. None imports
   `package:flutter/material.dart`.
7. **Cash drawer:** off by default. When on, it opens only when cash was just
   taken, never on a reprint.
8. **Damascus time** is a fixed UTC+3 (no daylight saving since 2022), not a
   time zone package.
9. **The receipt** follows the shop's paper receipt (Saleh, 2026-12-25). What
   it says about the shop is one file, `ReceiptBranding`. It never prints the
   seller, a price name, the exchange rate, the payment method or a cost. The
   amount in words (`amountInWords`) reads the digits shown next to it; it
   computes nothing. A 58 mm roll is laid out 256 points wide, so its text is
   a little smaller.
10. **Everyone connects, an admin configures** (Saleh, 2026-12-26):
   `connectPrinter` (every role) opens "الطابعة", chooses the printer and
   prints a test page; `managePrinter` (admin) changes the paper width and
   the cash drawer, which a worker sees read-only with "يغيّرها المدير". All
   of it belongs to the device, not to the user. Without a printer, the
   receipt opens this screen ("إعداد الطابعة") or is shared as a PDF
   (`PdfSharePrinter`: the printer's own image on one page).
11. **When it prints** (Saleh, 2026-12-27): "حفظ وطباعة" and "تسديد دين"
   print as the receipt opens; "حفظ فقط" opens it without printing;
   "إعادة الطباعة" is on every final or replaced invoice the user can see. A
   reprint is in USD while a debt is left, else in the currency it was paid
   in. A replaced invoice prints no remaining debt: its balance moved to the
   new invoice. A print that fails never touches what is saved.
12. **Short receipts** (Saleh, 2027-01-02): no QR code, a return uses the
   printed invoice number. Receipts have their own text and spacing
   (`KReceipt`), about 15% smaller than the app's.
13. **Copies** (Saleh, 2027-01-02): a sale prints one copy ("بيع في المستودع",
   the default), two ("توصيل") or none ("حفظ فقط"); a reprint asks for one or
   two. Two copies are two jobs of the same image, one after the other; only
   the first may open the drawer. When the second fails, only that one is
   printed again. The sale is finalized once, before any printing.

## Consequences

- We maintain a small Kotlin channel. CI builds it; only a real printer
  proves it.
- USB and Bluetooth printing are Android only. iPhones get network and PDF.
- The app targets API 36. When it moves to 37, network printing also needs
  the runtime permission `ACCESS_LOCAL_NETWORK`.
- Before and after a receipt the app asks the printer for its status (the USB
  port status, then `DLE EOT 2` and `4`). A printer that stays silent is
  asked once per print.
- When a printer answers no status, "sent" is all the app can know.
