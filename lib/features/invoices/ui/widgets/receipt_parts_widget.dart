import 'package:dental_warehouse/core/components/sahli_mark.dart';
import 'package:dental_warehouse/core/constants/design/k_receipt.dart';
import 'package:dental_warehouse/core/constants/design/receipt_branding.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/invoice/damascus_time.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// [text] on one line, made smaller when the paper is too narrow for it.
class ReceiptFitText extends StatelessWidget {
  const new(
    this.text, {
    required this.style,
    this.ltr = false,
    this.alignment = AlignmentDirectional.center,
    super.key,
  });

  final String text;
  final TextStyle style;

  /// Phone numbers, amounts and invoice numbers read left to right.
  final bool ltr;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      text,
      maxLines: 1,
      textDirection: ltr ? TextDirection.ltr : null,
      style: style,
    ),
  );
}

/// The top of every receipt: who the shop is.
class ReceiptHeader extends StatelessWidget {
  const new({required this.branding, super.key});

  final ReceiptBranding branding;

  @override
  Widget build(BuildContext context) {
    final b = branding;
    Widget small(String text) =>
        Text(text, textAlign: TextAlign.center, style: KReceipt.small);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b.showMark) ...[
          Center(
            child: SahliMark(height: KReceipt.mark, color: context.colors.ink),
          ),
          const SizedBox(height: KReceipt.gap),
        ],
        ReceiptFitText(b.name, style: KReceipt.name),
        if (b.tagline.isNotEmpty) small(b.tagline),
        if (b.phone.isNotEmpty)
          ReceiptFitText(b.phone, style: KReceipt.title, ltr: true),
        if (b.registrations.isNotEmpty)
          // A narrow roll breaks between two numbers, never inside one.
          small(
            [for (final r in b.registrations) r.replaceAll(' ', '\u00A0')]
                .join(' · '),
          ),
        if (b.address.isNotEmpty) small(b.address),
      ],
    );
  }
}

/// What the paper is ([title]: مبيعات, مرتجع, تسديد دين), its number, and
/// who and when, between two dashed lines.
class ReceiptInfo extends StatelessWidget {
  const new({
    required this.title,
    required this.number,
    this.subtitle,
    this.customer,
    this.at,
    this.note,
    super.key,
  });

  final String title;
  final String? number;

  /// The invoice this one replaces, or was replaced by.
  final String? subtitle;
  final String? customer;
  final DateTime? at;
  final String? note;

  /// Isolated left to right, or Arabic text would turn it to 2026-12-24.
  static final _date = DateFormat("'\u2066'd-M-yyyy'\u2069'", 'en');
  static final _time = DateFormat('HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final when = switch (at) {
      final at? => damascusTime(at),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ReceiptDashedLine(),
        Row(
          children: [
            Text(title, style: KReceipt.title),
            const SizedBox(width: KReceipt.side),
            if (number case final number?)
              Expanded(
                child: ReceiptFitText(
                  number,
                  style: KReceipt.number,
                  ltr: true,
                  alignment: AlignmentDirectional.centerEnd,
                ),
              ),
          ],
        ),
        if (subtitle case final text?) Text(text, style: KReceipt.strong),
        if (customer case final name?)
          Text(l10n.receiptCustomer(name), style: KReceipt.strong),
        if (when != null)
          Wrap(
            spacing: 2 * KReceipt.side,
            children: [
              Text(l10n.receiptDate(_date.format(when)), style: KReceipt.body),
              Text(_time.format(when), style: KReceipt.body),
            ],
          ),
        if (note case final note? when note.trim().isNotEmpty)
          Text(l10n.receiptNote(note.trim()), style: KReceipt.body),
        const ReceiptDashedLine(),
      ],
    );
  }
}

/// A dashed rule across the paper.
class ReceiptDashedLine extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(vertical: KReceipt.gap),
    child: CustomPaint(
      size: const Size(double.infinity, 1),
      painter: _DashPainter(context.colors.ink),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  static const double _dash = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += 2 * _dash) {
      final end = (x + _dash).clamp(0, size.width).toDouble();
      canvas.drawRect(Rect.fromLTRB(x, 0, end, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}

/// The end of every receipt: the return policy and the shop's signature.
/// There is no QR code: a return finds the invoice by its printed number.
class ReceiptFooter extends StatelessWidget {
  const new({required this.branding, super.key});

  final ReceiptBranding branding;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const ReceiptDashedLine(),
        if (branding.returnPolicy.isNotEmpty)
          Text(
            branding.returnPolicy,
            textAlign: TextAlign.center,
            style: KReceipt.strong,
          ),
        if (branding.signature.isNotEmpty)
          Text(branding.signature, style: KReceipt.title),
      ],
    );
  }
}
