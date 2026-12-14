/// Laravel invoice numbers look like `INV-202612-00013`
/// (`INV-<yyyymm>-<5 digits>`).
final RegExp _invoiceNumber = RegExp(r'^INV-\d{6}-\d{5}$');

/// The invoice number typed in [text] (trimmed, upper case), or `null`
/// when [text] is not a whole invoice number. A whole number is looked up
/// with `GET /invoices/number/{n}`, so a worker typing another worker's
/// invoice learns why it is not in the list.
String? invoiceNumberIn(String text) {
  final normalized = text.trim().toUpperCase();
  return _invoiceNumber.hasMatch(normalized) ? normalized : null;
}
