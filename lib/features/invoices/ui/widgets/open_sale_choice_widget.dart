import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The sale the seller left unfinished, offered before the new-sale screen
/// shows anything else: "متابعة الفاتورة المفتوحة" opens it, "إلغاؤها"
/// cancels it. The total is the server's, in [currency]. Null callbacks
/// show the buttons disabled.
class OpenSaleChoiceWidget extends StatelessWidget {
  const new({
    required this.sale,
    required this.currency,
    required this.onContinue,
    required this.onCancel,
    super.key,
  });

  final InvoiceModel sale;
  final Currency currency;
  final VoidCallback? onContinue;
  final VoidCallback? onCancel;

  static final _time = DateFormat('HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.openSaleTitle, style: typo.title.copyWith(color: colors.ink)),
        const SizedBox(height: KSpacing.s4),
        Text(
          l10n.openSaleMessage,
          style: typo.body.copyWith(color: colors.muted),
        ),
        const SizedBox(height: KSpacing.s16),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: KRadii.cardAll,
            border: Border.all(color: colors.border),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sale.customer?.name ?? l10n.walkInCustomer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    PriceText.value(sale.totals.adjusted.inCurrency(currency)),
                  ],
                ),
                if (sale.expiresAt case final at?) ...[
                  const SizedBox(height: KSpacing.s8),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: KSpacing.s16,
                        color: colors.muted,
                      ),
                      const SizedBox(width: KSpacing.s4),
                      Text(
                        l10n.saleExpiresAt(_time.format(at.toLocal())),
                        style: typo.label.copyWith(
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: KSpacing.s16),
        AppButton(
          label: l10n.openSaleContinue,
          expand: true,
          onPressed: onContinue,
        ),
        const SizedBox(height: KSpacing.s8),
        AppButton(
          label: l10n.openSaleCancel,
          variant: AppButtonVariant.danger,
          expand: true,
          onPressed: onCancel,
        ),
      ],
    );
  }
}
