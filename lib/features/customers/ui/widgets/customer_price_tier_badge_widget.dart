import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// The server's `price_tier_label` when sent, otherwise the app's own name.
extension CustomerPriceTierLabel on CustomerModel {
  String priceTierText(AppLocalizations l10n) =>
      priceTierLabel ?? l10n.tierGeneric(priceTier);
}

/// Pill with the customer's price tier, one tint per tier.
class CustomerPriceTierBadgeWidget extends StatelessWidget {
  const new({required this.customer, super.key});

  final CustomerModel customer;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (customer.priceTier) {
      PriceTier.first => (colors.primaryTint, colors.primaryStrong),
      PriceTier.second => (colors.surfaceAlt, colors.ink),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: KRadii.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KSpacing.s8,
          vertical: KSpacing.s4,
        ),
        child: Text(
          customer.priceTierText(context.l10n),
          maxLines: 1,
          style: context.typo.caption.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
