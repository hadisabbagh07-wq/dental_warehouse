import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/utils/amount_text_formatter.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// Amount input: USD with cents or whole SYP, typed left to right with
/// equal-width digits. Arabic-Indic digits are accepted; the text is
/// parsed by `AmountInput.parse` (never `double`). Thousands are grouped
/// while typing (`1,000,000`, [AmountTextFormatter]).
class MoneyField extends StatelessWidget {
  const new({
    required this.label,
    required this.currency,
    this.controller,
    this.errorText,
    this.onChanged,
    this.textInputAction,
    this.optional = false,
    super.key,
  });

  final String label;
  final Currency currency;
  final TextEditingController? controller;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;

  /// An optional amount starts empty, with no "0" hint: empty means "not
  /// sent", which a "0" would hide.
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final usd = currency == Currency.usd;
    return AppTextField(
      label: label,
      controller: controller,
      errorText: errorText,
      onChanged: onChanged,
      textInputAction: textInputAction,
      ltr: true,
      tabularFigures: true,
      hintText: optional
          ? null
          : usd
          ? '0.00'
          : '0',
      suffixText: usd ? r'$' : MoneyFormatter.sypSuffix,
      keyboardType: TextInputType.numberWithOptions(decimal: usd),
      inputFormatters: [AmountTextFormatter(currency)],
    );
  }
}
