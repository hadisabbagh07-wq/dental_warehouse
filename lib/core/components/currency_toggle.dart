import 'package:dental_warehouse/core/components/segmented_switch.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses which currency prices or a payment are shown in.
class CurrencyToggle extends StatelessWidget {
  const new({required this.selected, required this.onChanged, super.key});

  final Currency selected;
  final ValueChanged<Currency>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SegmentedSwitch<Currency>(
      selected: selected,
      onChanged: onChanged,
      options: [
        SegmentOption(value: Currency.syp, label: l10n.currencySyp),
        SegmentOption(value: Currency.usd, label: l10n.currencyUsd),
      ],
    );
  }
}
