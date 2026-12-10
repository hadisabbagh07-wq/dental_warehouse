import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/returns/return_calculator.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// One line of the invoice in the return: its sold price, how many were
/// sold and how many may still come back, and a stepper capped at that.
class ReturnLineWidget extends StatelessWidget {
  const new({
    required this.line,
    required this.returnable,
    required this.quantity,
    required this.onChanged,
    super.key,
  });

  final SaleInvoiceLineModel line;
  final ReturnableLine returnable;
  final int quantity;

  /// Null while saving.
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final left = returnable.returnable;
    return Container(
      padding: const EdgeInsetsDirectional.all(KSpacing.s12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(
          color: quantity > 0 ? colors.primary : colors.border,
          width: quantity > 0 ? 1.5 : 1,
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
                  line.name,
                  style: typo.bodyStrong.copyWith(
                    color: left == 0 ? colors.muted : colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: KSpacing.s8),
              PriceText(line.unitPrice, size: PriceSize.small),
            ],
          ),
          const SizedBox(height: KSpacing.s8),
          Row(
            children: [
              Expanded(
                child: Text(
                  left == 0
                      ? l10n.returnLineAllBack
                      : l10n.returnLineState(returnable.sold, left),
                  style: typo.label.copyWith(color: colors.muted),
                ),
              ),
              if (left > 0)
                QuantityStepper(
                  value: quantity,
                  min: 0,
                  max: left,
                  onChanged: onChanged,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
