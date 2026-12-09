import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// The invoice's lines as sold (snapshot prices), each with how many
/// came back. An overridden line shows "سعر معدّل" and the original
/// struck through, as on the sale screen.
class InvoiceLinesCardWidget extends StatelessWidget {
  const new({required this.details, super.key});

  final InvoiceDetailsModel details;

  @override
  Widget build(BuildContext context) {
    final lines = details.invoice.lines;
    return InfoCard(
      title: context.l10n.invoiceLinesSection(lines.length),
      children: [
        for (final (i, line) in lines.indexed) ...[
          if (i > 0) Divider(color: context.colors.border),
          _Line(line: line, returned: details.lines[i].returnedQuantity),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.line, required this.returned});

  final SaleInvoiceLineModel line;
  final int returned;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  line.name,
                  style: typo.bodyStrong.copyWith(color: colors.ink),
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              PriceText(line.total),
            ],
          ),
          const SizedBox(height: KSpacing.s4),
          Wrap(
            spacing: KSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.invoiceLineQuantity(line.quantity),
                style: typo.label.copyWith(
                  color: colors.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              PriceText(
                line.unitPrice,
                size: PriceSize.small,
                color: colors.muted,
                original: line.overridden ? line.basePrice : null,
              ),
              if (line.overridden)
                Text(
                  l10n.priceOverridden,
                  style: typo.label.copyWith(color: colors.primaryStrong),
                ),
            ],
          ),
          if (returned > 0) ...[
            const SizedBox(height: KSpacing.s4),
            Row(
              children: [
                Icon(
                  Icons.undo_rounded,
                  size: KSpacing.s16,
                  color: colors.onDangerTint,
                ),
                const SizedBox(width: KSpacing.s4),
                Text(
                  l10n.invoiceLineReturned(returned, line.quantity),
                  style: typo.label.copyWith(color: colors.onDangerTint),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
