import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// The invoice's lines as the server sent them, in [currency], each with
/// how many came back. An edited price shows "سعر معدّل" and the list
/// price struck through, as on the sale screen.
class InvoiceLinesCardWidget extends StatelessWidget {
  const new({required this.invoice, required this.currency, super.key});

  final InvoiceModel invoice;
  final Currency currency;

  @override
  Widget build(BuildContext context) => InfoCard(
    title: context.l10n.invoiceLinesSection(invoice.items.length),
    children: [
      for (final (i, line) in invoice.items.indexed) ...[
        if (i > 0) Divider(color: context.colors.border),
        _Line(line: line, currency: currency),
      ],
    ],
  );
}

class _Line extends StatelessWidget {
  const new({required this.line, required this.currency});

  final InvoiceItemModel line;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final returned = line.returnedQuantity;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  line.productName,
                  style: typo.bodyStrong.copyWith(color: colors.ink),
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              PriceText.value(line.adjustedLineTotal.inCurrency(currency)),
            ],
          ),
          const SizedBox(height: KSpacing.s4),
          Wrap(
            spacing: KSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (line.priceTier case final tier?)
                Text(
                  l10n.tierShort(line.priceLabels, tier),
                  style: typo.label.copyWith(color: colors.primaryStrong),
                ),
              Text(
                l10n.invoiceLineQuantity(
                  l10n.quantityIn(line.unitName, line.quantity),
                ),
                style: typo.label.copyWith(
                  color: colors.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              PriceText.value(
                line.adjustedUnitPrice.inCurrency(currency),
                size: PriceSize.small,
                color: colors.muted,
                originalValue: line.isPriceEdited
                    ? line.realUnitPrice?.inCurrency(currency)
                    : null,
              ),
              if (line.isPriceEdited)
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
                  color: colors.muted,
                ),
                const SizedBox(width: KSpacing.s4),
                Text(
                  l10n.invoiceLineReturned(
                    '$returned',
                    l10n.quantityIn(line.unitName, line.quantity),
                  ),
                  style: typo.label.copyWith(color: colors.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
