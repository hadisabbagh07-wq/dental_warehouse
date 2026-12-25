import 'package:dental_warehouse/core/constants/design/receipt_branding.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_parts_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/receipt_totals_box_widget.dart';
import 'package:material_ui/material_ui.dart';

/// "طباعة صفحة تجربة": the shop details, Arabic text, borders, an amount
/// and a QR code, to judge a printer by. It is no invoice.
class ReceiptTestPageWidget extends StatelessWidget {
  const new({this.branding = ReceiptBranding.shop, super.key});

  final ReceiptBranding branding;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sample = MoneyValue.parse(188500, Currency.syp);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptHeader(branding: branding),
        const ReceiptDashedLine(),
        Text(
          l10n.receiptTestTitle,
          textAlign: TextAlign.center,
          style: context.typo.headline,
        ),
        Text(
          l10n.receiptTestMessage,
          textAlign: TextAlign.center,
          style: context.typo.body,
        ),
        const ReceiptDashedLine(),
        ReceiptTotalsBoxWidget(
          inWords: sample,
          rows: [(label: l10n.receiptNet, amount: sample, strong: true)],
        ),
        ReceiptFooter(branding: branding, qrData: l10n.receiptTestTitle),
      ],
    );
  }
}
