import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

enum PriceSize { small, medium, large }

/// Shows a price with tabular figures; formatting comes from
/// [MoneyFormatter]. When [original] is set (an overridden invoice line) the
/// original price is shown struck through beside it.
class PriceText extends StatelessWidget {
  const new(
    this.amount, {
    this.original,
    this.size = PriceSize.medium,
    this.color,
    this.formatter = const MoneyFormatter(),
    super.key,
  });

  final Money amount;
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
    final main = _money(amount, style);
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
  Widget _money(Money money, TextStyle style) => Text(
    formatter.format(money),
    style: style,
    maxLines: 1,
    textDirection: money.currency == Currency.usd ? TextDirection.ltr : null,
  );
}
