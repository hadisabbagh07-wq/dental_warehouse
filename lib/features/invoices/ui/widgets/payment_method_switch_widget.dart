import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// The name of a payment method ("نقداً", "بطاقة", "تحويل بنكي").
String paymentMethodLabel(AppLocalizations l10n, PaymentMethod method) =>
    switch (method) {
      PaymentMethod.card => l10n.paymentMethodCard,
      PaymentMethod.bankTransfer => l10n.paymentMethodBank,
      PaymentMethod.cash || PaymentMethod.unknown => l10n.paymentMethodCash,
    };

/// The v12 payment methods: cash (default), card, bank transfer.
class PaymentMethodSwitchWidget extends StatelessWidget {
  const new({required this.selected, required this.onChanged, super.key});

  final PaymentMethod selected;

  /// Null disables the switch (while saving).
  final ValueChanged<PaymentMethod>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SegmentedSwitch<PaymentMethod>(
      selected: selected,
      onChanged: onChanged,
      options: [
        for (final m in const [
          PaymentMethod.cash,
          PaymentMethod.card,
          PaymentMethod.bankTransfer,
        ])
          SegmentOption(value: m, label: paymentMethodLabel(l10n, m)),
      ],
    );
  }
}
