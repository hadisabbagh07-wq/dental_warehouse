import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

enum PriceSize { small, medium, large }

/// Shows a price with tabular figures; formatting comes from
/// [MoneyFormatter]. When [original] is set (an overridden invoice line) the
/// original price is shown struck through beside it.
class PriceText extends StatelessWidget {
  const new(
    Money this.amount, {
    this.original,
    this.size = PriceSize.medium,
    this.color,
    this.formatter = const MoneyFormatter(),
    super.key,
  }) : value = null;

  /// A server amount (one side of a `MoneyPair`), shown as sent: USD with
  /// 2 decimals, SYP with none (display only).
  const new value(
    MoneyValue this.value, {
    this.size = PriceSize.medium,
    this.color,
    this.formatter = const MoneyFormatter(),
    super.key,
  }) : amount = null,
       original = null;

  final Money? amount;
  final MoneyValue? value;
  final Money? original;
  final PriceSize size;

  /// Defaults to primaryStrong (prices, CLAUDE.md section 6).
  final Color? color;
  final MoneyFormatter formatter;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    final colors = context.colors;
    final style = switch (size) {
      PriceSize.small => typo.priceSmall.copyWith(
        color: color ?? colors.primaryStrong,
      ),
      PriceSize.medium => typo.price.copyWith(
        color: color ?? colors.primaryStrong,
      ),
      PriceSize.large => typo.priceLarge.copyWith(
        color: color ?? colors.primaryStrong,
      ),
    };
    final main = switch ((amount, value)) {
      (final Money money, _) => _money(money, style),
      (_, final MoneyValue v) => _text(
        formatter.formatValue(v),
        style,
        ltr: v.currency == Currency.usd,
      ),
      _ => const SizedBox.shrink(),
    };
    final was = original;
    if (was == null) return main;

    final wasText = formatter.format(was);
    return Wrap(
      spacing: KSpacing.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        main,
        Semantics(
          label: context.l10n.originalPrice(wasText),
          excludeSemantics: true,
          child: _money(
            was,
            typo.priceSmall.copyWith(
              color: colors.muted,
              decoration: TextDecoration.lineThrough,
              decorationColor: colors.muted,
            ),
          ),
        ),
      ],
    );
  }

  /// USD is laid out left-to-right so "$" stays before the number inside
  /// Arabic text; SYP follows the surrounding RTL direction.
  Widget _money(Money money, TextStyle style) => _text(
    formatter.format(money),
    style,
    ltr: money.currency == Currency.usd,
  );

  static Widget _text(String text, TextStyle style, {required bool ltr}) =>
      Text(
        text,
        style: style,
        maxLines: 1,
        textDirection: ltr ? TextDirection.ltr : null,
      );
}
