import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_labels.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_form/product_form_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/units_fields_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The units of a new product: closed until "إضافة وحدات" is tapped, since
/// most products have a single unit.
class ProductFormUnitsWidget extends StatelessWidget {
  const new({required this.state, super.key});

  final ProductFormEditing state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ProductFormCubit>();
    final s = state;
    final idle = !s.submitting;
    final options = s.unitOptions;
    if (options == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.unitsNone,
            style: context.typo.label.copyWith(color: context.colors.muted),
          ),
          const SizedBox(height: KSpacing.s8),
          if (s.unitsError case final error?) ...[
            StatusBanner(message: l10n.errorMessage(error)),
            const SizedBox(height: KSpacing.s8),
          ],
          AppButton(
            label: l10n.unitsAdd,
            icon: Icons.inventory_2_outlined,
            variant: AppButtonVariant.secondary,
            isLoading: s.loadingUnits,
            onPressed: idle ? () => unawaited(cubit.addUnits()) : null,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UnitsFieldsWidget(
          options: options,
          draft: s.values.units,
          labels: s.priceLabels ?? PriceLabelSet.fallback,
          currency: s.values.currency,
          fieldErrors: s.fieldErrors,
          enabled: idle,
          onChanged: (units, field) => cubit.setUnits(units, field: field),
        ),
        const SizedBox(height: KSpacing.s8),
        AppButton(
          label: l10n.unitsRemoveAll,
          variant: AppButtonVariant.ghost,
          onPressed: idle ? cubit.removeUnits : null,
        ),
      ],
    );
  }
}
