import 'dart:async';

import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_shell/nav_clearance.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_cubit.dart';
import 'package:dental_warehouse/features/customers/providers/customers_list/customers_list_state.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_price_tier_chips_widget.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Customers tab (needs `manageCustomers`): search, list, add.
class CustomersScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<CustomersListCubit>();
      unawaited(cubit.load());
      return cubit;
    },
    child: const _CustomersView(),
  );
}

class _CustomersView extends StatefulWidget {
  const new();

  @override
  State<_CustomersView> createState() => _CustomersViewState();
}

class _CustomersViewState extends State<_CustomersView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  CustomersListCubit get _cubit => context.read<CustomersListCubit>();

  /// After add, edit or delete the list is refreshed in place.
  Future<void> _open(
    String name, {
    Map<String, String> params = const {},
  }) async {
    await context.pushNamed<Object?>(name, pathParameters: params);
    if (mounted) unawaited(_cubit.refresh());
  }

  void _clearSearch() {
    _search.clear();
    unawaited(_cubit.clearSearch());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = context.watch<SessionCubit>().state.user;
    final canAdd = user?.can(Permission.manageCustomers) ?? false;
    void add() => unawaited(_open(Routes.customerNewName));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navCustomers),
        actions: [
          if (canAdd)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: KSpacing.s8),
              child: TextButton.icon(
                onPressed: add,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(l10n.addCustomer),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KSpacing.s16,
              KSpacing.s8,
              KSpacing.s16,
              KSpacing.s12,
            ),
            child: AppSearchField(
              controller: _search,
              hintText: l10n.customersSearchHint,
              onChanged: _cubit.queryChanged,
            ),
          ),
          BlocSelector<CustomersListCubit, CustomersListState, PriceTier?>(
            selector: (s) => s.priceTier,
            builder: (context, priceTier) => CustomerPriceTierChipsWidget(
              selected: priceTier,
              onSelected: (r) => unawaited(_cubit.priceTierChanged(r)),
            ),
          ),
          const SizedBox(height: KSpacing.s8),
          Expanded(
            child: BlocBuilder<CustomersListCubit, CustomersListState>(
              builder: (context, state) => switch (state) {
                CustomersListInitial() || CustomersListLoading() =>
                  const _Padded(child: CustomerRowsSkeletonWidget()),
                final CustomersListEmpty s when !s.isFiltered => _centered(
                  child: EmptyState(
                    icon: Icons.groups_outlined,
                    title: l10n.customersNoneTitle,
                    message: l10n.customersNoneMessage,
                    actionLabel: canAdd ? l10n.addCustomer : null,
                    onAction: canAdd ? add : null,
                  ),
                ),
                CustomersListEmpty(:final query, :final priceTier) => _centered(
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: l10n.customersNoResultsTitle(
                      query.isEmpty && priceTier != null
                          ? l10n.tierGeneric(priceTier)
                          : query,
                    ),
                    message: l10n.customersNoResultsMessage,
                    actionLabel: l10n.clearSearchAction,
                    onAction: _clearSearch,
                  ),
                ),
                CustomersListFailure(:final error)
                    when error.type == ApiErrorType.network =>
                  _centered(child: ErrorState.offline(onRetry: _cubit.load)),
                CustomersListFailure(:final error) => _centered(
                  child: ErrorState(
                    title: l10n.customersLoadError,
                    message: l10n.errorMessage(error),
                    onRetry: _cubit.load,
                  ),
                ),
                final CustomersListSuccess s => _CustomerList(
                  state: s,
                  onOpen: (c) => unawaited(
                    _open(
                      Routes.customerDetailsName,
                      params: {'id': '${c.id.value}'},
                    ),
                  ),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerList extends StatelessWidget {
  const new({required this.state, required this.onOpen});

  final CustomersListSuccess state;
  final ValueChanged<CustomerModel> onOpen;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CustomersListCubit>();
    final stale = state.staleError;
    final customers = state.customers;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < KSpacing.bottomNavClearance * 3) {
          unawaited(cubit.loadMore());
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: cubit.refresh,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsetsDirectional.only(
            start: KSpacing.s16,
            end: KSpacing.s16,
            bottom: context.navClearance,
          ),
          itemCount: customers.length + 2,
          separatorBuilder: (_, i) =>
              SizedBox(height: i == 0 ? 0 : KSpacing.s8),
          itemBuilder: (context, i) {
            if (i == 0) {
              if (stale == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: KSpacing.s8),
                child: stale.type == ApiErrorType.network
                    ? StatusBanner.offline(onRetry: cubit.refresh)
                    : StatusBanner(
                        message: context.l10n.errorMessage(stale),
                        onRetry: cubit.refresh,
                      ),
              );
            }
            if (i == customers.length + 1) {
              return state.loadingMore
                  ? const Padding(
                      padding: EdgeInsetsDirectional.all(KSpacing.s16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : const SizedBox.shrink();
            }
            final customer = customers[i - 1];
            return CustomerRowWidget(
              customer: customer,
              onTap: () => onOpen(customer),
            );
          },
        ),
      ),
    );
  }
}

class _Padded extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsetsDirectional.symmetric(horizontal: KSpacing.s16),
    child: child,
  );
}

Widget _centered({required Widget child}) =>
    CenteredScroll(bottomPadding: KSpacing.bottomNavClearance, child: child);
