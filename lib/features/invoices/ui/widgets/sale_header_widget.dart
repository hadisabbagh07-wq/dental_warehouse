import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// Top of the sale: the currency prices are shown in, when the draft
/// expires, and the customer
/// ("زبون نقدي" until one is picked). Each line has its own price switch
/// (`SaleLineWidget`). Null callbacks show the controls disabled (offline,
/// or a change on its way).
class SaleHeaderWidget extends StatelessWidget {
  const new({
    required this.currency,
    required this.customer,
    required this.onCurrency,
    this.onCustomer,
    this.expiresAt,
    super.key,
  });

  final Currency currency;
  final CustomerModel? customer;
  final ValueChanged<Currency> onCurrency;

  /// Picks a customer; null shows the chip without an action.
  final VoidCallback? onCustomer;

  /// When the server drops the draft; shown in the device's time.
  final DateTime? expiresAt;

  static final _time = DateFormat('HH:mm', 'en');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final label = context.typo.label.copyWith(color: colors.muted);
    final name = customer?.name ?? l10n.walkInCustomer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(l10n.saleShowPricesIn, style: label)),
            if (expiresAt case final at?) ...[
              Icon(
                Icons.schedule_rounded,
                size: KSpacing.s16,
                color: colors.muted,
              ),
              const SizedBox(width: KSpacing.s4),
              Text(
                l10n.saleExpiresAt(_time.format(at.toLocal())),
                style: label,
              ),
            ],
          ],
        ),
        const SizedBox(height: KSpacing.s4),
        CurrencyToggle(selected: currency, onChanged: onCurrency),
        const SizedBox(height: KSpacing.s12),
        Semantics(
          button: onCustomer != null,
          label: '${l10n.saleCustomerLabel}: $name',
          excludeSemantics: true,
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: KRadii.pillAll,
              side: BorderSide(color: colors.border),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onCustomer,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: KSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: KSpacing.s16,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        customer == null
                            ? Icons.person_outline_rounded
                            : Icons.person_rounded,
                        color: colors.primary,
                      ),
                      const SizedBox(width: KSpacing.s8),
                      Text(l10n.saleCustomerLabel, style: label),
                      const SizedBox(width: KSpacing.s8),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typo.bodyStrong.copyWith(
                            color: colors.ink,
                          ),
                        ),
                      ),
                      if (onCustomer != null)
                        Icon(Icons.chevron_right_rounded, color: colors.muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
