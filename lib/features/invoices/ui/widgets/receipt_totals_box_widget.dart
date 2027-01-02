import 'package:dental_warehouse/core/constants/design/k_receipt.dart';
import 'package:dental_warehouse/core/logic/business/money/amount_in_words.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:material_ui/material_ui.dart';

/// One amount of the totals box; the strong one is large.
typedef ReceiptTotal = ({String label, MoneyValue amount, bool strong});

/// The box under the lines: the amounts, and one of them written in words.
/// On a narrow roll the words go below.
class ReceiptTotalsBoxWidget extends StatelessWidget {
  const new({required this.rows, required this.inWords, super.key});

  final List<ReceiptTotal> rows;
  final MoneyValue inWords;

  /// The narrowest box with room for the words beside the amounts.
  static const double _besideFrom = 260;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final line = BorderSide(color: context.colors.ink);
      final beside = constraints.maxWidth >= _besideFrom;

      final words = Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KReceipt.side,
          vertical: KReceipt.cell,
        ),
        child: Text(
          amountInWords(inWords),
          textAlign: beside ? TextAlign.start : TextAlign.center,
          style: KReceipt.small.copyWith(fontWeight: FontWeight.w700),
        ),
      );
      final amounts = Column(
        children: [
          for (final (n, row) in rows.indexed)
            // Beside tall words, the rows share the height.
            Flexible(
              flex: beside ? 1 : 0,
              fit: beside ? FlexFit.tight : FlexFit.loose,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: n == 0 ? null : Border(top: line),
                ),
                child: _Row(row),
              ),
            ),
        ],
      );

      return DecoratedBox(
        decoration: BoxDecoration(border: Border.fromBorderSide(line)),
        child: beside
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 2, child: Center(child: words)),
                    VerticalDivider(width: 1, color: line.color),
                    Expanded(flex: 3, child: amounts),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  amounts,
                  Divider(height: 1, color: line.color),
                  words,
                ],
              ),
      );
    },
  );
}

class _Row extends StatelessWidget {
  const new(this.row);

  final ReceiptTotal row;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: KReceipt.side,
        vertical: KReceipt.cell,
      ),
      child: Row(
        children: [
          Text(row.label, style: row.strong ? KReceipt.title : KReceipt.strong),
          const SizedBox(width: KReceipt.side),
          Expanded(
            child: ReceiptFitText(
              const MoneyFormatter().formatFigures(row.amount),
              style: (row.strong ? KReceipt.number : KReceipt.strong).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              ltr: true,
              alignment: AlignmentDirectional.centerEnd,
            ),
          ),
        ],
      ),
    );
  }
}
