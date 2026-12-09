import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_sheet.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/money.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customer_details/customer_details_state.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_type_badge_widget.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/info_card_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One customer: contact data, type, organization, notes; for users with
/// `viewDebts` the credit limit and the debts section; "تعديل" and, with
/// `deleteCustomer`, "حذف الزبون".
class CustomerDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final CustomerId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<CustomerDetailsCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: BlocListener<CustomerDetailsCubit, CustomerDetailsState>(
      listenWhen: (_, s) => s is CustomerDetailsDeleted,
      listener: (context, _) => context.canPop()
          ? context.pop()
          : context.goNamed(Routes.customersName),
      child: const _DetailsView(),
    ),
  );
}

class _DetailsView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CustomerDetailsCubit>();
    final state = context.watch<CustomerDetailsCubit>().state;
    final user = context.watch<SessionCubit>().state.user;

    final body = switch (state) {
      CustomerDetailsInitial() ||
      CustomerDetailsLoading() ||
      CustomerDetailsDeleted() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      CustomerDetailsNotFound() => CenteredScroll(
        child: EmptyState(
          icon: Icons.person_off_outlined,
          title: l10n.customerNotFoundTitle,
          message: l10n.customerNotFoundMessage,
          actionLabel: l10n.backToCustomers,
          // A deep link has nothing to go back to: open the list instead.
          onAction: () => context.canPop()
              ? context.pop()
              : context.goNamed(Routes.customersName),
        ),
      ),
      CustomerDetailsFailure(:final error)
          when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.load)),
      CustomerDetailsFailure(:final error) => CenteredScroll(
        child: ErrorState(
          title: l10n.customerLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final CustomerDetailsSuccess s when user != null => _Details(
        state: s,
        user: user,
      ),
      CustomerDetailsSuccess() => const SizedBox.shrink(),
    };

    return Scaffold(
      // The name is the page headline, so the bar names the page.
      appBar: AppBar(title: Text(l10n.customerDetailsTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Details extends StatelessWidget {
  const new({required this.state, required this.user});

  final CustomerDetailsSuccess state;
  final AppUserModel user;

  Future<void> _edit(BuildContext context) async {
    final cubit = context.read<CustomerDetailsCubit>();
    await context.pushNamed<Object?>(
      Routes.customerEditName,
      pathParameters: {'id': '${state.customer.id.value}'},
    );
    unawaited(cubit.load());
  }

  Future<void> _delete(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<CustomerDetailsCubit>();
    final name = state.customer.name;
    final confirmed = await showConfirmSheet(
      context: context,
      title: l10n.deleteCustomerTitle,
      message: l10n.deleteCustomerMessage(name),
      confirmLabel: l10n.deleteCustomerConfirm(name),
      cancelLabel: l10n.cancel,
      confirmIcon: Icons.delete_outline_rounded,
    );
    if (confirmed) await cubit.delete();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final c = state.customer;
    final error = state.actionError;
    final cubit = context.read<CustomerDetailsCubit>();
    final limit = c.creditLimit;
    final showDebts = user.can(Permission.viewDebts);
    const money = MoneyFormatter();
    String amount(Money? m) => m == null ? l10n.noCreditLimit : money.format(m);

    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        if (error != null) ...[
          if (error.type == ApiErrorType.network)
            StatusBanner.offline(onRetry: cubit.load)
          else
            StatusBanner(message: l10n.errorMessage(error)),
          const SizedBox(height: KSpacing.s12),
        ],
        Text(c.name, style: typo.headline.copyWith(color: colors.ink)),
        const SizedBox(height: KSpacing.s8),
        Row(
          children: [
            CustomerTypeBadgeWidget(type: c.type),
            if (c.organization case final org?) ...[
              const SizedBox(width: KSpacing.s8),
              Expanded(
                child: Text(
                  org,
                  style: typo.label.copyWith(color: colors.muted),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: KSpacing.s16),
        InfoCardWidget(
          title: l10n.contactSection,
          children: [
            InfoLineWidget(label: l10n.phoneLabel, value: c.phone, ltr: true),
            if (c.phone2 case final phone2?)
              InfoLineWidget(label: l10n.phone2Label, value: phone2, ltr: true),
            if (c.address case final address?)
              InfoLineWidget(label: l10n.addressLabel, value: address),
          ],
        ),
        if (c.notes case final notes?) ...[
          const SizedBox(height: KSpacing.s12),
          InfoCardWidget(
            title: l10n.notesLabel,
            children: [
              Text(notes, style: typo.body.copyWith(color: colors.ink)),
            ],
          ),
        ],
        if (showDebts && limit != null) ...[
          const SizedBox(height: KSpacing.s12),
          InfoCardWidget(
            title: l10n.creditLimitSection,
            children: [
              InfoLineWidget(
                label: l10n.creditLimitUsdLabel,
                value: amount(limit.usd),
                ltr: limit.usd != null,
              ),
              InfoLineWidget(
                label: l10n.creditLimitSypLabel,
                value: amount(limit.syp),
                ltr: limit.syp != null,
              ),
            ],
          ),
        ],
        if (showDebts) ...[
          const SizedBox(height: KSpacing.s12),
          InfoCardWidget(
            title: l10n.debtsSection,
            children: [
              Text(
                l10n.debtsComingSoon,
                style: typo.label.copyWith(color: colors.muted),
              ),
            ],
          ),
        ],
        const SizedBox(height: KSpacing.s24),
        if (user.can(Permission.manageCustomers))
          AppButton(
            label: l10n.editCustomer,
            icon: Icons.edit_outlined,
            onPressed: state.deleting ? null : () => unawaited(_edit(context)),
          ),
        if (user.can(Permission.deleteCustomer)) ...[
          const SizedBox(height: KSpacing.s8),
          AppButton(
            label: l10n.deleteCustomer,
            icon: Icons.delete_outline_rounded,
            variant: AppButtonVariant.secondary,
            isLoading: state.deleting,
            onPressed: state.deleting
                ? null
                : () => unawaited(_delete(context)),
          ),
        ],
      ],
    );
  }
}
