import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/return_model.dart';
import 'package:material_ui/material_ui.dart';

/// What was tapped back so far (saved on the server, waiting for the
/// reissue), with the server's total.
class ReturnPendingCardWidget extends StatelessWidget {
  const new({required this.pending, required this.currency, super.key});

  final ReturnModel pending;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return InfoCard(
      title: l10n.returnPendingTitle,
      children: [
        for (final line in pending.items)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.returnPendingLine(
                      line.quantity,
                      l10n.itemInUnit(line.productName, line.unitName),
                    ),
                    style: typo.body.copyWith(color: colors.ink),
                  ),
                ),
                PriceText.value(
                  line.lineTotal.inCurrency(currency),
                  size: PriceSize.small,
                ),
              ],
            ),
          ),
        Divider(color: colors.border),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.returnAmount,
                style: typo.bodyStrong.copyWith(color: colors.ink),
              ),
            ),
            PriceText.value(pending.total.inCurrency(currency)),
          ],
        ),
      ],
    );
  }
}
