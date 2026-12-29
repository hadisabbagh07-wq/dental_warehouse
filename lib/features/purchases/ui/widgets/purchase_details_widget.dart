import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_status_badge_widget.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// A purchase invoice: number and status, its details, then its lines.
/// Amounts are never shown (purchases carry costs).
class PurchaseDetailsWidget extends StatelessWidget {
  const new({required this.purchase, super.key});

  final PurchaseModel purchase;

  static final _date = DateFormat('yyyy/MM/dd', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final p = purchase;
    final at = p.purchasedAt ?? p.createdAt;
    final supplierInvoice = p.supplierInvoiceNumber;
    final notes = p.notes;
    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                p.purchaseNumber,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                style: typo.title.copyWith(
                  color: colors.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            PurchaseStatusBadgeWidget(purchase: p),
          ],
        ),
        const SizedBox(height: KSpacing.s16),
        InfoCard(
          title: l10n.purchaseInfoTitle,
          children: [
            _Line(l10n.purchaseSupplierLabel, p.supplierName),
            if (supplierInvoice != null && supplierInvoice.isNotEmpty)
              _Line(
                l10n.purchaseSupplierInvoiceLabel,
                supplierInvoice,
                ltr: true,
              ),
            if (at != null)
              _Line(l10n.purchaseDateLabel, _date.format(at), ltr: true),
            _Line(
              l10n.purchaseCurrencyLabel,
              p.currency == MoneyCurrency.usd
                  ? l10n.currencyUsd
                  : l10n.currencySyp,
            ),
            if (p.user case final user?)
              _Line(l10n.purchaseEnteredByLabel, user.name),
            if (p.cancelledBy case final by?)
              _Line(l10n.purchaseCancelledByLabel, by.name),
            if (notes != null && notes.isNotEmpty)
              _Line(l10n.purchaseNotesLabel, notes),
          ],
        ),
        const SizedBox(height: KSpacing.s16),
        InfoCard(
          title: l10n.purchaseLinesTitle,
          children: [
            for (final line in p.items) _LineItem(line),
            Text(
              l10n.purchaseCostsHidden,
              style: typo.label.copyWith(color: colors.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const new(this.label, this.value, {this.ltr = false});

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: typo.label.copyWith(color: colors.muted)),
        const SizedBox(width: KSpacing.s12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            textDirection: ltr ? TextDirection.ltr : null,
            style: typo.body.copyWith(color: colors.ink),
          ),
        ),
      ],
    );
  }
}

class _LineItem extends StatelessWidget {
  const new(this.line);

  final PurchaseItemModel line;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final code = line.productCode;
    final stock = line.stockQuantityNow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          line.productName,
          style: typo.bodyStrong.copyWith(color: colors.ink),
        ),
        if (code != null) ...[
          const SizedBox(height: KSpacing.s4),
          Text(
            code,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            style: typo.label.copyWith(color: colors.muted),
          ),
        ],
        const SizedBox(height: KSpacing.s4),
        Row(
          children: [
            Text(
              l10n.purchaseLineQuantity(
                l10n.quantityIn(line.unitName, line.quantity),
              ),
              style: typo.label.copyWith(color: colors.ink),
            ),
            const Spacer(),
            if (stock != null)
              Text(
                l10n.purchaseLineStockNow('$stock'),
                style: typo.label.copyWith(color: colors.muted),
              ),
          ],
        ),
      ],
    );
  }
}
