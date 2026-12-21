import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_status_badge_widget.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// One purchase in the list: supplier, number, date, how many lines and
/// pieces, and its status. Never an amount (purchases carry costs).
class PurchaseRowWidget extends StatelessWidget {
  const new({required this.purchase, required this.onTap, super.key});

  final PurchaseModel purchase;
  final VoidCallback onTap;

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final p = purchase;
    final at = p.purchasedAt ?? p.createdAt;
    final when = at == null ? '' : _date.format(at);
    final counts = l10n.purchaseCounts(p.itemsCount, p.totalQuantity);
    final supplierInvoice = p.supplierInvoiceNumber;
    final muted = typo.label.copyWith(
      color: colors.muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      button: true,
      label: [
        p.supplierName,
        p.purchaseNumber,
        when,
        counts,
        ?p.statusLabel,
      ].join('، '),
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: KRadii.cardAll,
          side: BorderSide(color: colors.border),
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
                        p.supplierName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typo.bodyStrong.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(width: KSpacing.s8),
                    PurchaseStatusBadgeWidget(purchase: p),
                  ],
                ),
                const SizedBox(height: KSpacing.s4),
                Row(
                  children: [
                    Text(
                      p.purchaseNumber,
                      textDirection: TextDirection.ltr,
                      style: muted,
                    ),
                    const SizedBox(width: KSpacing.s8),
                    Expanded(
                      child: Text(
                        when,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        style: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KSpacing.s4),
                Text(counts, style: typo.label.copyWith(color: colors.ink)),
                if (supplierInvoice != null && supplierInvoice.isNotEmpty) ...[
                  const SizedBox(height: KSpacing.s4),
                  Text(
                    l10n.purchaseSupplierInvoice(supplierInvoice),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
