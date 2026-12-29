import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/stock/unit_words.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:material_ui/material_ui.dart';

/// The lines of an invoice as a bordered table: الصنف، الكمية، الإفرادي،
/// الإجمالي, the unit under the quantity ("2" over "علبة").
/// A long name wraps; a long amount gets smaller. The name always
/// keeps at least a third of the paper.
class ReceiptItemsTableWidget extends StatelessWidget {
  const new({required this.items, required this.currency, super.key});

  final List<InvoiceItemModel> items;
  final Currency currency;

  static const _amountWidth = MinColumnWidth(
    IntrinsicColumnWidth(),
    FractionColumnWidth(0.25),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    const formatter = MoneyFormatter();
    final text = context.typo.label.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final head = context.typo.label.copyWith(
      color: colors.surface,
      fontWeight: FontWeight.w700,
    );

    Widget cell(Widget child) => Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: KSpacing.s4,
        vertical: KSpacing.s4,
      ),
      child: child,
    );
    Widget figure(String value, TextStyle style, {bool ltr = true}) =>
        cell(ReceiptFitText(value, style: style, ltr: ltr));

    return Table(
      border: TableBorder.all(color: colors.ink),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FlexColumnWidth(),
        1: MinColumnWidth(IntrinsicColumnWidth(), FractionColumnWidth(0.16)),
        2: _amountWidth,
        3: _amountWidth,
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: colors.ink),
          children: [
            cell(Text(l10n.receiptColumnItem, style: head)),
            figure(l10n.receiptColumnQuantity, head, ltr: false),
            figure(l10n.receiptColumnUnitPrice, head, ltr: false),
            figure(l10n.receiptColumnTotal, head, ltr: false),
          ],
        ),
        for (final item in items)
          TableRow(
            children: [
              cell(Text(item.productName, style: text)),
              if (item.unitName case final unit?)
                cell(
                  Column(
                    children: [
                      ReceiptFitText('${item.quantity}', style: text),
                      ReceiptFitText(
                        unitWord(unit, item.quantity),
                        style: text,
                      ),
                    ],
                  ),
                )
              else
                figure('${item.quantity}', text),
              figure(
                formatter.formatFigures(
                  item.adjustedUnitPrice.inCurrency(currency),
                ),
                text,
              ),
              figure(
                formatter.formatFigures(
                  item.adjustedLineTotal.inCurrency(currency),
                ),
                text,
              ),
            ],
          ),
      ],
    );
  }
}
