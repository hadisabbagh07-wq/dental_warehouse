import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:material_ui/material_ui.dart';

/// The server's `status_label` of a purchase: green when it is in stock,
/// red when cancelled.
class PurchaseStatusBadgeWidget extends StatelessWidget {
  const new({required this.purchase, super.key});

  final PurchaseModel purchase;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = purchase.statusLabel;
    if (label == null || label.isEmpty) return const SizedBox.shrink();
    final cancelled = purchase.status == PurchaseStatus.cancelled;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: KSpacing.s8,
        vertical: KSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: cancelled ? colors.dangerTint : colors.successTint,
        borderRadius: KRadii.pillAll,
      ),
      child: Text(
        label,
        style: context.typo.label.copyWith(
          color: cancelled ? colors.onDangerTint : colors.onSuccessTint,
        ),
      ),
    );
  }
}
