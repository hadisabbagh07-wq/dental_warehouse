import 'package:dental_warehouse/core/logic/business/money/amount_typing.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:flutter/services.dart';

/// Groups thousands while an amount is typed (`1,000,000`); the rules and
/// the cursor are in [AmountTyping].
class AmountTextFormatter extends TextInputFormatter {
  new(this.currency);

  final Currency currency;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final edit = AmountTyping.reformat(
      old: oldValue.text,
      typed: newValue.text,
      cursor: newValue.selection.isValid
          ? newValue.selection.extentOffset
          : newValue.text.length,
      currency: currency,
    );
    return TextEditingValue(
      text: edit.text,
      selection: TextSelection.collapsed(offset: edit.cursor),
    );
  }
}
