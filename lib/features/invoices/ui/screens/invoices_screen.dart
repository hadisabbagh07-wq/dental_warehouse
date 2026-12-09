import 'dart:async';

import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_summary_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoices_filter_bar_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Invoices tab (D8): today's sales by default, another day from the day
/// chip, a search by number or customer across every date, and type and
/// return-status chips. A row opens the invoice.
class InvoicesScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<InvoicesListCubit>();
      unawaited(cubit.load());
      return cubit;
    },
    child: const _InvoicesView(),
  );
}

class _InvoicesView extends StatefulWidget {
  const new();

  @override
  State<_InvoicesView> createState() => _InvoicesViewState();
}

class _InvoicesViewState extends State<_InvoicesView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  InvoicesListCubit get _cubit => context.read<InvoicesListCubit>();

  /// After a return or a correction the row may change: refresh in place.
  Future<void> _open(InvoiceSummaryModel invoice) async {
    await context.pushNamed<Object?>(
      Routes.invoiceDetailsName,
      pathParameters: {'id': '${invoice.id.value}'},
    );
    if (mounted) unawaited(_cubit.refresh());
  }

  Future<void> _pickDay() async {
    final today = _cubit.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _cubit.state.query.day,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
    );
    if (picked != null && mounted) unawaited(_cubit.setDay(picked));
  }

  void _clearSearch() {
    _search.clear();
    unawaited(_cubit.clearSearch());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = context.watch<SessionCubit>().state.user;
    final canSell = user?.can(Permission.createSalesInvoice) ?? false;
    final cubit = _cubit;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navInvoices)),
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
              hintText: l10n.invoicesSearchHint,
              onChanged: cubit.textChanged,
            ),
          ),
          BlocBuilder<InvoicesListCubit, InvoicesListState>(
            buildWhen: (a, b) => a.query != b.query,
            builder: (context, state) => InvoicesFilterBarWidget(
              query: state.query,
              today: cubit.today,
              onPickDay: () => unawaited(_pickDay()),
              onToggleType: (t) => unawaited(cubit.toggleType(t)),
              onToggleStatus: (s) => unawaited(cubit.toggleStatus(s)),
            ),
          ),
          const SizedBox(height: KSpacing.s12),
          Expanded(
            child: BlocBuilder<InvoicesListCubit, InvoicesListState>(
              builder: (context, state) => switch (state) {
                InvoicesListInitial() || InvoicesListLoading() => const _Padded(
                  child: InvoiceRowsSkeletonWidget(),
                ),
                InvoicesListEmpty(:final query) when query.searchesAllDates =>
                  _centered(
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: l10n.invoicesNoResultsTitle(query.text),
                      message: l10n.invoicesNoResultsMessage,
                      actionLabel: l10n.clearSearchAction,
                      onAction: _clearSearch,
                    ),
                  ),
                InvoicesListEmpty() when state.filtered => _centered(
                  child: EmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: l10n.invoicesFilteredEmptyTitle,
                    message: l10n.invoicesFilteredEmptyMessage,
                    actionLabel: l10n.clearFilters,
                    onAction: () => unawaited(cubit.clearFilters()),
                  ),
                ),
                InvoicesListEmpty(:final query) when query.day == cubit.today =>
                  _centered(
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: l10n.invoicesNoneTodayTitle,
                      message: l10n.invoicesEmptyMessage,
                      actionLabel: canSell ? l10n.newSaleInvoice : null,
                      onAction: canSell
                          ? () => unawaited(
                              context.pushNamed<Object?>(Routes.newSaleName),
                            )
                          : null,
                    ),
                  ),
                InvoicesListEmpty(:final query) => _centered(
                  child: EmptyState(
                    icon: Icons.event_busy_outlined,
                    title: l10n.invoicesNoneDayTitle(
                      invoiceDayLabel(l10n, query.day, cubit.today),
                    ),
                    message: l10n.invoicesNoneDayMessage,
                    actionLabel: l10n.invoicesToday,
                    onAction: () => unawaited(cubit.setDay(cubit.today)),
                  ),
                ),
                InvoicesListFailure(:final error)
                    when error.type == ApiErrorType.network =>
                  _centered(child: ErrorState.offline(onRetry: cubit.load)),
                InvoicesListFailure(:final error) => _centered(
                  child: ErrorState(
                    title: l10n.invoicesLoadError,
                    message: l10n.errorMessage(error),
                    onRetry: cubit.load,
                  ),
                ),
                final InvoicesListSuccess s => _InvoiceList(
                  state: s,
                  onOpen: (i) => unawaited(_open(i)),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceList extends StatelessWidget {
  const new({required this.state, required this.onOpen});

  final InvoicesListSuccess state;
  final ValueChanged<InvoiceSummaryModel> onOpen;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<InvoicesListCubit>();
    final stale = state.staleError;
    final invoices = state.invoices;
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
          padding: const EdgeInsetsDirectional.only(
            start: KSpacing.s16,
            end: KSpacing.s16,
            bottom: KSpacing.bottomNavClearance,
          ),
          itemCount: invoices.length + 2,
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
            if (i == invoices.length + 1) {
              return state.loadingMore
                  ? const Padding(
                      padding: EdgeInsetsDirectional.all(KSpacing.s16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : const SizedBox.shrink();
            }
            final invoice = invoices[i - 1];
            return InvoiceRowWidget(
              invoice: invoice,
              showDate: state.query.searchesAllDates,
              onTap: () => onOpen(invoice),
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
