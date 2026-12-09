import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_details_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_return_model.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// The customer-facing return receipt, the width of the 80 mm paper:
/// the return and invoice numbers, the lines that came back at the price
/// they were sold for, then the value, what came off the invoice's debt
/// and what was refunded in cash.
class ReturnReceiptWidget extends StatelessWidget {
  const new({required this.saved, required this.details, super.key});

  final SaleReturnModel saved;

  /// The invoice the return belongs to (names and sold prices).
  final InvoiceDetailsModel details;

  static final _date = DateFormat('yyyy/MM/dd  HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const formatter = MoneyFormatter();
    final small = typo.label.copyWith(color: colors.muted);
    final i = details.invoice;
    final byLine = {
      for (final (n, s) in details.lines.indexed) s.lineId: i.lines[n],
    };
    const divider = Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: KSpacing.s8),
      child: Divider(height: 1),
    );
    return Container(
      width: KSpacing.receiptWidth,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: KRadii.cardAll,
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.appTitle,
            textAlign: TextAlign.center,
            style: typo.title.copyWith(color: colors.ink),
          ),
          const SizedBox(height: KSpacing.s4),
          Text(
            l10n.returnReceiptNumber(saved.number),
            textAlign: TextAlign.center,
            style: typo.bodyStrong.copyWith(color: colors.ink),
          ),
          Text(
            l10n.returnReceiptForInvoice(i.number),
            textAlign: TextAlign.center,
            style: small,
          ),
          Text(
            _date.format(saved.createdAt.toLocal()),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: small,
          ),
          divider,
          _Pair(
            label: l10n.saleCustomerLabel,
            value: i.customer?.name ?? l10n.walkInCustomer,
          ),
          if (saved.createdByName case final seller?)
            _Pair(label: l10n.receiptSeller, value: seller),
          divider,
          for (final l in saved.lines)
            if (byLine[l.lineId] case final line?) ...[
              Text(line.name, style: typo.body.copyWith(color: colors.ink)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.receiptLineDetail(
                        l.quantity,
                        formatter.format(line.unitPrice),
                      ),
                      style: small,
                    ),
                  ),
                  _Money(line.unitPrice.times(l.quantity)),
                ],
              ),
              const SizedBox(height: KSpacing.s8),
            ],
          divider,
          _Pair(label: l10n.returnAmount, money: saved.amount, strong: true),
          if (saved.debtReduction.isPositive)
            _Pair(label: l10n.returnDebtReduction, money: saved.debtReduction),
          _Pair(label: l10n.returnCashRefund, money: saved.cashRefund),
          divider,
          Text(l10n.receiptThanks, textAlign: TextAlign.center, style: small),
        ],
      ),
    );
  }
}

class _Money extends StatelessWidget {
  const new(this.amount, {this.strong = false});

  final Money amount;
  final bool strong;

  @override
  Widget build(BuildContext context) => Text(
    const MoneyFormatter().format(amount),
    textDirection: amount.currency == Currency.usd ? TextDirection.ltr : null,
    style: (strong ? context.typo.bodyStrong : context.typo.body).copyWith(
      color: context.colors.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class _Pair extends StatelessWidget {
  const new({required this.label, this.value, this.money, this.strong = false});

  final String label;
  final String? value;
  final Money? money;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = (strong ? context.typo.bodyStrong : context.typo.body)
        .copyWith(color: context.colors.ink);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s4),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: style)),
            if (money case final m?)
              _Money(m, strong: strong)
            else
              Flexible(
                child: Text(
                  value ?? '',
                  textAlign: TextAlign.end,
                  style: style,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
