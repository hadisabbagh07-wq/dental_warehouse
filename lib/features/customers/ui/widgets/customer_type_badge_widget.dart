import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Arabic name of a customer type, for the type chips.
extension CustomerTypeText on AppLocalizations {
  String customerType(CustomerType type) => switch (type) {
    CustomerType.doctor => customerTypeDoctor,
    CustomerType.student => customerTypeStudent,
    CustomerType.pharmacist => customerTypePharmacist,
    CustomerType.lab => customerTypeLab,
    CustomerType.public => customerTypePublic,
  };
}

/// The server's `type_label` when sent, otherwise the app's own name;
/// null when the customer has no known type.
extension CustomerTypeLabel on CustomerModel {
  String? typeText(AppLocalizations l10n) =>
      typeLabel ??
      switch (type) {
        final t? => l10n.customerType(t),
        null => null,
      };
}

/// Pill with the customer's type, one tint per type.
class CustomerTypeBadgeWidget extends StatelessWidget {
  const new({required this.customer, super.key});

  final CustomerModel customer;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = customer.typeText(context.l10n);
    if (text == null) return const SizedBox.shrink();
    final (background, foreground) = switch (customer.type) {
      CustomerType.pharmacist => (colors.primaryTint, colors.primaryStrong),
      CustomerType.doctor => (colors.successTint, colors.onSuccessTint),
      CustomerType.student => (colors.warningTint, colors.onWarningTint),
      CustomerType.lab => (colors.surfaceAlt, colors.primaryStrong),
      CustomerType.public || null => (colors.surfaceAlt, colors.ink),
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
          text,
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
