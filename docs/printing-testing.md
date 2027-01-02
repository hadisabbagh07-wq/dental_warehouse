# Testing a printer

A short check with the real printer. It needs no server: a dev build with
`USE_FAKE_DATA=true` prints on the real printer too.

```
flutter build apk --debug -t lib/main_dev.dart --dart-define=USE_FAKE_DATA=true
```

The APK is `build/app/outputs/flutter-apk/app-debug.apk`.

## 1. OTG on the counter phone (MIUI)

Counter phone: Xiaomi Redmi Note 11 Pro, Android 13, MIUI 14.0.3.

1. Open الإعدادات and search for **OTG**. If there is a switch, turn it on
   (Xiaomi puts it under Additional settings on some models). If nothing is
   found, go on: step 2 is the real check.
2. Put the OTG adapter in the **phone**, then a USB stick or a mouse in the
   adapter. The stick shows up in the file manager, or a pointer appears on
   the screen. If neither happens, the adapter or the port is the problem,
   not the printer.
3. Swap the stick for the printer's USB cable. The printer has its own power
   and must be on: it takes none from the phone.

## 2. USB printer (XP-Q838L)

| # | Do | Expect |
|---|---|---|
| 1 | Install the app and sign in. Turn the printer on and plug it in | Android asks to open the app for the printer. Tick "always", then OK |
| 2 | الإعدادات ← الطابعة | The printer is listed as "موصولة". Tap it |
| 3 | "طباعة صفحة تجربة" | Clear Arabic, joined letters, straight borders, 188,500, one cut at the end. The smallest text (tagline, tax number, address, amount in words) reads easily at arm's length |
| 4 | Look at both edges of the paper | Nothing is cut off. If it is, try "58 مم" and note it |
| 5 | Pull the cable out, then print | "الطابعة غير موصولة" with "إعادة المحاولة" |
| 6 | Plug it in again, then "إعادة المحاولة" | It prints. Note whether Android asked again |
| 7 | Android asks and you refuse, then print | The app asks; refuse again: "لم يُسمح للتطبيق باستخدام الطابعة" |
| 8 | Open the cover, then print | "غطاء الطابعة مفتوح" (or another message: note it) |
| 9 | Take the roll out, close the cover, then print | "انتهى ورق الطابعة" (or another message: note it) |
| 10 | Close the app, open it again, then الطابعة | The same printer is still chosen |
| 11 | Sign out, sign in as a worker, open الإعدادات | "الطابعة" shows the printer and the test page; paper width and cash drawer are greyed out with "يغيّرها المدير" |

Rows 8 and 9 depend on what the printer reports. A printer that reports
nothing may show "الطابعة لا تستجيب", or no error at all.

## 3. Printing a sale

| # | Do | Expect |
|---|---|---|
| 1 | Sell five things in cash, leave "بيع في المستودع", then "حفظ مدفوعة كاملة وطباعة" | The receipt opens and prints by itself, once. It is about 11 cm long, with the invoice number and no QR code |
| 2 | "إعادة الطباعة" on that receipt | One more copy |
| 3 | Sell again, choose "حفظ فقط", then "حفظ مدفوعة كاملة" | Nothing prints until "طباعة" |
| 4 | Pull the cable out, then "حفظ مدفوعة كاملة وطباعة" | "الفاتورة محفوظة. الطابعة غير موصولة…" Plug it in, then "إعادة المحاولة": it prints, and there is still one invoice in the list |
| 5 | الفواتير ← any invoice ← "إعادة الطباعة" ← "نسخة واحدة", then again with "نسختان" | The same receipt, once and then twice |
| 6 | As an admin, "تسديد دين" on a debt | The payment receipt prints: customer, amount, what is left, no payment method |
| 7 | With the cash drawer on, repeat rows 1, 2 and 5 | The drawer opens on row 1 only |
| 8 | Sell in cash, choose "توصيل", then "حفظ مدفوعة وطباعة نسختين" | Two identical receipts, each cut. The drawer opens once |
| 9 | The same, but open the cover as soon as the first receipt is cut | "الفاتورة محفوظة. طُبعت نسخة واحدة فقط…" with "طباعة النسخة الثانية". Close the cover and tap it: one receipt, and one invoice in the list |

## 4. Is the small text readable?

Receipt text is about 15% smaller than before. The smallest (the address, the
table, the amount in words) is 12 points: letters up to 2.7 mm on an 80 mm
roll and 2.25 mm on 58 mm. Print a sale with long product names and a return,
and read them where receipts are used. If a word is hard to read, the sizes are
in one file: `lib/core/constants/design/k_receipt.dart`.

## If something is wrong

Write down the row, the message on the screen, and take a photo of the paper.
Useful too: does Windows print on the same printer with the same cable?
