import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/constants/design/k_radii.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_customer_picker/sale_customer_picker_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// What the picker returns: the chosen customer (null for "زبون نقدي"),
/// or `add` when "إضافة زبون" was tapped. A closed picker returns null.
typedef PickedCustomer = ({InvoiceCustomerModel? customer, bool add});

/// Opens the customer picker above the payment sheet.
Future<PickedCustomer?> showCustomerPicker(BuildContext context) =>
    showAppSheet<PickedCustomer>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) {
          final cubit = sl<SaleCustomerPickerCubit>();
          unawaited(cubit.start());
          return cubit;
        },
        child: const CustomerPickerSheetWidget(),
      ),
    );

/// Search and pick the customer of a sale.
class CustomerPickerSheetWidget extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleCustomerPickerCubit>();
    final state = context.watch<SaleCustomerPickerCubit>().state;
    void pick(InvoiceCustomerModel? c) =>
        Navigator.pop<PickedCustomer>(context, (customer: c, add: false));

    return AppBottomSheet(
      title: l10n.chooseCustomerTitle,
      actions: [
        AppButton(
          label: l10n.addCustomer,
          icon: Icons.person_add_alt_1_rounded,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () => Navigator.pop<PickedCustomer>(context, (
            customer: null,
            add: true,
          )),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchField(
            hintText: l10n.customersSearchHint,
            onChanged: cubit.textChanged,
          ),
          const SizedBox(height: KSpacing.s12),
          _CustomerTile(
            icon: Icons.person_outline_rounded,
            name: l10n.walkInCustomer,
            onTap: () => pick(null),
          ),
          const SizedBox(height: KSpacing.s8),
          switch (state) {
            SaleCustomerPickerLoading() => const LoadingSkeleton(count: 3),
            SaleCustomerPickerEmpty(:final query) => EmptyState(
              icon: Icons.person_search_rounded,
              title: query.isEmpty
                  ? l10n.customersNoneTitle
                  : l10n.customersNoResultsTitle(query),
              message: l10n.customersNoResultsMessage,
            ),
            SaleCustomerPickerFailure(:final error)
                when error.type == ApiErrorType.network =>
              ErrorState.offline(onRetry: () => unawaited(cubit.retry())),
            SaleCustomerPickerFailure() => ErrorState(
              title: l10n.customersLoadError,
              onRetry: () => unawaited(cubit.retry()),
            ),
            SaleCustomerPickerResults(:final customers) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in customers) ...[
                  _CustomerTile(
                    icon: Icons.person_rounded,
                    name: c.name,
                    phone: c.phone,
                    onTap: () =>
                        pick(InvoiceCustomerModel(id: c.id, name: c.name)),
                  ),
                  const SizedBox(height: KSpacing.s8),
                ],
              ],
            ),
          },
        ],
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.name,
    required this.onTap,
    this.phone,
  });

  final IconData icon;
  final String name;
  final String? phone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    return Material(
      color: colors.surfaceAlt,
      borderRadius: KRadii.cardAll,
      child: InkWell(
        borderRadius: KRadii.cardAll,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: KSpacing.minTouchTarget),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: KSpacing.s12,
              vertical: KSpacing.s8,
            ),
            child: Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: KSpacing.s12),
                Expanded(
                  child: Text(
                    name,
                    style: typo.bodyStrong.copyWith(color: colors.ink),
                  ),
                ),
                if (phone case final p?)
                  Text(
                    p,
                    textDirection: TextDirection.ltr,
                    style: typo.label.copyWith(color: colors.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
