import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:material_ui/material_ui.dart';

/// The open invoice, floating above the bottom nav of the catalog: how many
/// products it has and the server's total. Opens the sale.
class CartBarWidget extends StatelessWidget {
  const new({
    required this.productCount,
    required this.total,
    required this.onOpen,
    super.key,
  });

  /// The space the bar takes at the end of the list.
  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(KSpacing.cartBar);

  final int productCount;
  final MoneyValue total;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final style = context.typo.label.copyWith(color: colors.onPrimary);
    final strong = context.typo.price.copyWith(color: colors.onPrimary);
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: KRadii.cardAll,
          boxShadow: context.elevation.nav,
        ),
        child: Material(
          color: colors.primaryFill,
          borderRadius: KRadii.cardAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Container(
              constraints: BoxConstraints(minHeight: heightOf(context)),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: KSpacing.s16,
                vertical: KSpacing.s8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.cartProducts(productCount), style: style),
                        Text(
                          const MoneyFormatter().formatValue(total),
                          style: strong,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: KSpacing.s8),
                  Text(l10n.cartView, style: style),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: colors.onPrimary,
                    size: KSpacing.s20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
