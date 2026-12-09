import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Arabic name of a customer type.
extension CustomerTypeText on AppLocalizations {
  String customerType(CustomerType type) => switch (type) {
    CustomerType.clinic => customerTypeClinic,
    CustomerType.dentist => customerTypeDentist,
    CustomerType.student => customerTypeStudent,
    CustomerType.other => customerTypeOther,
  };
}

/// Pill with the customer type, one tint per type.
class CustomerTypeBadgeWidget extends StatelessWidget {
  const new({required this.type, super.key});

  final CustomerType type;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (type) {
      CustomerType.clinic => (colors.primaryTint, colors.primaryStrong),
      CustomerType.dentist => (colors.successTint, colors.onSuccessTint),
      CustomerType.student => (colors.warningTint, colors.onWarningTint),
      CustomerType.other => (colors.surfaceAlt, colors.ink),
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
          context.l10n.customerType(type),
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
