import 'package:dental_warehouse/core/components/price_not_set_text.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// One price on the details page: its tier name and the server's amount in
/// the chosen currency (display only), or "غير محدد" when [value] is null.
class TierPriceCardWidget extends StatelessWidget {
  const new({required this.label, required this.value, super.key});

  final String label;
  final MoneyValue? value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Container(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      child: MergeSemantics(
        // Label and price share a line; at large text sizes the price
        // wraps below the label instead of squeezing it.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: KSpacing.s12,
          runSpacing: KSpacing.s8,
          children: [
            Text(label, style: typo.bodyStrong.copyWith(color: colors.ink)),
            switch (value) {
              final value? => PriceText.value(value, size: PriceSize.large),
              null => const PriceNotSetText(),
            },
          ],
        ),
      ),
    );
  }
}
