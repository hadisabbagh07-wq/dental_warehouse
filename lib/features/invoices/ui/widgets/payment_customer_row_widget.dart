import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:material_ui/material_ui.dart';

/// The customer of the sale in the payment sheet, with "اختيار زبون" and
/// "إضافة زبون". [missing]: credit or partial without a customer.
class PaymentCustomerRowWidget extends StatelessWidget {
  const new({
    required this.customer,
    required this.missing,
    required this.onChoose,
    required this.onAdd,
    super.key,
  });

  final InvoiceCustomerModel? customer;
  final bool missing;
  final VoidCallback? onChoose;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Row(
            children: [
              Text(
                l10n.saleCustomerLabel,
                style: typo.label.copyWith(color: colors.muted),
              ),
              const SizedBox(width: KSpacing.s8),
              Expanded(
                child: Text(
                  customer?.name ?? l10n.walkInCustomer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typo.bodyStrong.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
        ),
        if (missing) ...[
          const SizedBox(height: KSpacing.s4),
          Text(
            l10n.customerRequiredForDebt,
            style: typo.label.copyWith(color: colors.danger),
          ),
        ],
        const SizedBox(height: KSpacing.s8),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: customer == null
                    ? l10n.chooseCustomer
                    : l10n.changeCustomer,
                icon: Icons.person_search_rounded,
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: onChoose,
              ),
            ),
            const SizedBox(width: KSpacing.s8),
            Expanded(
              child: AppButton(
                label: l10n.addCustomer,
                icon: Icons.person_add_alt_1_rounded,
                variant: AppButtonVariant.ghost,
                expand: true,
                onPressed: onAdd,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
