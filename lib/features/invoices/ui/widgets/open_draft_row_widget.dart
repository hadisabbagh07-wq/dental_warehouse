import 'package:dental_warehouse/core/components/price_text.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One open draft: customer, total in [currency] (the server's value),
/// number, when it expires, and "الحالية" on the sale open now
/// ([isCurrent]). The row opens the sale; null [onTap] while one opens.
class OpenDraftRowWidget extends StatelessWidget {
  const new({
    required this.draft,
    required this.currency,
    required this.onTap,
    this.isCurrent = false,
    this.isOpening = false,
    super.key,
  });

  final InvoiceModel draft;
  final Currency currency;
  final VoidCallback? onTap;
  final bool isCurrent;
  final bool isOpening;

  static final _time = DateFormat('HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final customer = draft.customer?.name ?? l10n.walkInCustomer;
    final total = draft.totals.adjusted.inCurrency(currency);
    final expires = switch (draft.expiresAt) {
      final at? => l10n.saleExpiresAt(_time.format(at.toLocal())),
      null => null,
    };
    final muted = typo.label.copyWith(
      color: colors.muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: [
        draft.invoiceNumber,
        customer,
        const MoneyFormatter().formatValue(total),
        ?expires,
        if (isCurrent) l10n.draftCurrent,
      ].join('، '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(color: isCurrent ? colors.primary : colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(KSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        customer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    PriceText.value(total),
                  ],
                ),
                const SizedBox(height: KSpacing.s4),
                Text(
                  draft.invoiceNumber,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  style: muted,
                ),
                const SizedBox(height: KSpacing.s8),
                Row(
                  children: [
                    if (expires != null) ...[
                      Icon(
                        Icons.schedule_rounded,
                        size: KSpacing.s16,
                        color: colors.muted,
                      ),
                      const SizedBox(width: KSpacing.s4),
                      Text(expires, style: muted),
                    ],
                    const Spacer(),
                    if (isOpening)
                      const SizedBox.square(
                        dimension: KSpacing.s16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (isCurrent)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryTint,
                          borderRadius: KRadii.pillAll,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: KSpacing.s8,
                            vertical: KSpacing.s4,
                          ),
                          child: Text(
                            l10n.draftCurrent,
                            style: typo.caption.copyWith(
                              color: colors.primaryStrong,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
