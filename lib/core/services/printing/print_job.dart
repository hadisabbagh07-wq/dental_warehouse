import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/payment_model.dart';
import 'package:meta/meta.dart';

/// What to print. It carries the server's data, not a widget, so callers
/// know nothing about images or printers.
@immutable
sealed class PrintJob {
  const new();

  /// Whether cash changed hands just now. The drawer opens only then, and
  /// only when the option is on (Saleh, 2026-12-25).
  bool get tookCash;
}

/// A final invoice, right after the sale or again later ([isReprint]).
final class InvoicePrintJob extends PrintJob {
  const new({
    required this.invoice,
    required this.currency,
    this.isReprint = false,
  });

  final InvoiceModel invoice;

  /// The currency the amounts print in.
  final Currency currency;
  final bool isReprint;

  @override
  bool get tookCash =>
      !isReprint &&
      invoice.payments.any(
        (p) => p.method == PaymentMethod.cash && !p.isVoided,
      );
}

/// The receipt of one debt payment.
final class PaymentPrintJob extends PrintJob {
  const new({required this.payment, required this.invoice});

  final PaymentModel payment;

  /// The invoice read again after the payment; null when that failed.
  final InvoiceModel? invoice;

  @override
  bool get tookCash =>
      payment.method == PaymentMethod.cash && !payment.isVoided;
}

/// "طباعة صفحة تجربة" from the printer settings.
final class TestPagePrintJob extends PrintJob {
  const new();

  @override
  bool get tookCash => false;
}
