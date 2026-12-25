import 'package:dental_warehouse/core/components/qr_code_view.dart';
import 'package:dental_warehouse/core/components/sahli_mark.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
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
    final typo = context.typo;
    final b = branding;
    Widget small(String text) =>
        Text(text, textAlign: TextAlign.center, style: typo.label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b.showMark) ...[
          Center(
            child: SahliMark(
              height: KSpacing.receiptMark,
              color: context.colors.ink,
            ),
          ),
          const SizedBox(height: KSpacing.s8),
        ],
        ReceiptFitText(b.name, style: typo.display),
        if (b.tagline.isNotEmpty) small(b.tagline),
        if (b.phone.isNotEmpty)
          ReceiptFitText(b.phone, style: typo.headline, ltr: true),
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
    final typo = context.typo;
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
            Text(title, style: typo.title),
            const SizedBox(width: KSpacing.s8),
            if (number case final number?)
              Expanded(
                child: ReceiptFitText(
                  number,
                  style: typo.headline,
                  ltr: true,
                  alignment: AlignmentDirectional.centerEnd,
                ),
              ),
          ],
        ),
        if (subtitle case final text?) Text(text, style: typo.bodyStrong),
        if (customer case final name?)
          Text(l10n.receiptCustomer(name), style: typo.bodyStrong),
        if (when != null)
          Wrap(
            spacing: KSpacing.s16,
            children: [
              Text(l10n.receiptDate(_date.format(when)), style: typo.body),
              Text(_time.format(when), style: typo.body),
            ],
          ),
        if (note case final note? when note.trim().isNotEmpty)
          Text(l10n.receiptNote(note.trim()), style: typo.body),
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
    padding: const EdgeInsetsDirectional.symmetric(vertical: KSpacing.s8),
    child: CustomPaint(
      size: const Size(double.infinity, 1),
      painter: _DashPainter(context.colors.ink),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += KSpacing.s8) {
      final end = (x + KSpacing.s4).clamp(0, size.width).toDouble();
      canvas.drawRect(Rect.fromLTRB(x, 0, end, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}

/// The end of every receipt: the return policy, a QR code of [qrData] (the
/// invoice number) and the shop's signature.
class ReceiptFooter extends StatelessWidget {
  const new({required this.branding, this.qrData, super.key});

  final ReceiptBranding branding;
  final String? qrData;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return Column(
      children: [
        const ReceiptDashedLine(),
        if (branding.returnPolicy.isNotEmpty)
          Text(
            branding.returnPolicy,
            textAlign: TextAlign.center,
            style: typo.bodyStrong,
          ),
        if (qrData case final data?)
          QrCodeView(data: data, size: KSpacing.receiptQr),
        if (branding.signature.isNotEmpty)
          Text(branding.signature, style: typo.title),
      ],
    );
  }
}
