import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Arabic name of a customer role, for the role chips.
extension CustomerRoleText on AppLocalizations {
  String customerRole(CustomerRole role) => switch (role) {
    CustomerRole.student => customerRoleStudent,
    CustomerRole.doctor => customerRoleDoctor,
    CustomerRole.pharmacist => customerRolePharmacist,
    CustomerRole.public => customerRolePublic,
  };
}

/// The server's `role_label` when sent, otherwise the app's own name.
extension CustomerRoleLabel on CustomerModel {
  String roleText(AppLocalizations l10n) =>
      roleLabel ?? l10n.customerRole(role);
}

/// Pill with the customer's role, one tint per role.
class CustomerRoleBadgeWidget extends StatelessWidget {
  const new({required this.customer, super.key});

  final CustomerModel customer;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (customer.role) {
      CustomerRole.pharmacist => (colors.primaryTint, colors.primaryStrong),
      CustomerRole.doctor => (colors.successTint, colors.onSuccessTint),
      CustomerRole.student => (colors.warningTint, colors.onWarningTint),
      CustomerRole.public => (colors.surfaceAlt, colors.ink),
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
          customer.roleText(context.l10n),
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
