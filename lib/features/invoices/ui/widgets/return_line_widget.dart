import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// One invoice line on the return screen: its sold price, how many may
/// still come back, a stepper capped at that, and "إرجاع".
class ReturnLineWidget extends StatelessWidget {
  const new({
    required this.item,
    required this.currency,
    required this.quantity,
    required this.busy,
    required this.onChanged,
    required this.onReturn,
    this.found = false,
    super.key,
  });

  final InvoiceItemModel item;
  final Currency currency;

  /// How many the next tap returns.
  final int quantity;

  /// This line is being returned now.
  final bool busy;

  /// Null while anything on the screen is busy.
  final ValueChanged<int>? onChanged;
  final VoidCallback? onReturn;

  /// The scanner found this line.
  final bool found;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final left = item.returnableQuantity;
    return Container(
      padding: const EdgeInsetsDirectional.all(KSpacing.s12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(
          color: found ? colors.primary : colors.border,
          width: found ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.productName,
                  style: typo.bodyStrong.copyWith(
                    color: left == 0 ? colors.muted : colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              PriceText.value(
                item.adjustedUnitPrice.inCurrency(currency),
                size: PriceSize.small,
              ),
            ],
          ),
          const SizedBox(height: KSpacing.s4),
          Text(
            left == 0
                ? l10n.returnLineAllBack
                : l10n.returnLineState(
                    l10n.quantityIn(item.unitName, item.quantity),
                    l10n.quantityIn(item.unitName, left),
                  ),
            style: typo.label.copyWith(color: colors.muted),
          ),
          if (left > 0) ...[
            const SizedBox(height: KSpacing.s8),
            Row(
              children: [
                QuantityStepper(
                  value: quantity,
                  max: left,
                  unit: item.unitName,
                  onChanged: onChanged,
                ),
                const Spacer(),
                Semantics(
                  label: l10n.returnItemSemantics(item.productName),
                  excludeSemantics: true,
                  button: true,
                  child: AppButton(
                    label: l10n.returnItemAction,
                    icon: Icons.undo_rounded,
                    variant: AppButtonVariant.secondary,
                    isLoading: busy,
                    onPressed: onReturn,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
