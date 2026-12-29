import 'dart:async';

import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_shell/nav_clearance.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/invoices_list/invoices_list_state.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoice_row_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/invoices_filter_bar_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Invoices tab, newest first: a worker's own invoices, every invoice for
/// an admin (the server decides). The search finds an invoice by number or
/// customer (name or shop), to start a return or a debt payment; another
/// seller's invoice number says so. An optional date range. A row opens
/// the invoice; "المسودات" lists the seller's open drafts.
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

  /// The invoice may change while open (a payment, a return): refresh
  /// the list in place when it closes.
  Future<void> _open(InvoiceModel invoice) async {
    await context.pushNamed<Object?>(
      Routes.invoiceDetailsName,
      pathParameters: {'id': '${invoice.id}'},
    );
    if (mounted) unawaited(_cubit.refresh());
  }

  /// A draft may be sold or cancelled from its list.
  Future<void> _openDrafts() async {
    await context.pushNamed<Object?>(Routes.openDraftsName);
    if (mounted) unawaited(_cubit.refresh());
  }

  Future<void> _pickRange() async {
    final today = _cubit.today;
    final query = _cubit.state.query;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
      initialDateRange: query.from == null || query.to == null
          ? null
          : DateTimeRange(start: query.from!, end: query.to!),
    );
    if (picked != null && mounted) {
      unawaited(_cubit.setRange(picked.start, picked.end));
    }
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
    final showSeller = user?.can(Permission.viewAllInvoices) ?? false;
    final seesDebts = user?.can(Permission.viewDebts) ?? false;
    final currency = context.watch<CurrencyCubit>().state;
    final cubit = _cubit;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navInvoices),
        actions: [
          if (canSell)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: KSpacing.s8),
              child: TextButton.icon(
                onPressed: () => unawaited(_openDrafts()),
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.primaryStrong,
                ),
                icon: const Icon(Icons.edit_note_rounded),
                label: Text(l10n.draftsTitle),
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
              hintText: l10n.invoicesSearchHint,
              onChanged: cubit.textChanged,
            ),
          ),
          BlocBuilder<InvoicesListCubit, InvoicesListState>(
            buildWhen: (a, b) => a.query != b.query,
            builder: (context, state) => InvoicesFilterBarWidget(
              query: state.query,
              onPickRange: () => unawaited(_pickRange()),
              onClearRange: () => unawaited(cubit.clearRange()),
              onDebtsOnly: seesDebts
                  ? (on) => unawaited(cubit.setDebtsOnly(on: on))
                  : null,
            ),
          ),
          const SizedBox(height: KSpacing.s12),
          Expanded(
            child: BlocBuilder<InvoicesListCubit, InvoicesListState>(
              builder: (context, state) => switch (state) {
                InvoicesListInitial() || InvoicesListLoading() => const _Padded(
                  child: InvoiceRowsSkeletonWidget(),
                ),
                InvoicesListForeign() => _centered(
                  child: EmptyState(
                    icon: Icons.lock_outline_rounded,
                    title: l10n.invoiceForeignTitle,
                    message: l10n.invoiceForeignMessage,
                    actionLabel: l10n.clearSearchAction,
                    onAction: _clearSearch,
                  ),
                ),
                InvoicesListEmpty(:final query) when query.searching =>
                  _centered(
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: l10n.invoicesNoResultsTitle(query.text),
                      message: l10n.invoicesNoResultsMessage,
                      actionLabel: l10n.clearSearchAction,
                      onAction: _clearSearch,
                    ),
                  ),
                InvoicesListEmpty(:final query) when query.hasRange =>
                  _centered(
                    child: EmptyState(
                      icon: Icons.event_busy_outlined,
                      title: l10n.invoicesNoneInRangeTitle,
                      message: l10n.invoicesNoneInRangeMessage,
                      actionLabel: l10n.invoicesClearRange,
                      onAction: () => unawaited(cubit.clearRange()),
                    ),
                  ),
                InvoicesListEmpty(:final query) when query.debtsOnly =>
                  _centered(
                    child: EmptyState(
                      icon: Icons.task_alt_rounded,
                      title: l10n.invoicesNoDebtsTitle,
                      message: l10n.invoicesNoDebtsMessage,
                      actionLabel: l10n.invoicesShowAll,
                      onAction: () => unawaited(cubit.setDebtsOnly(on: false)),
                    ),
                  ),
                InvoicesListEmpty() => _centered(
                  child: EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: l10n.invoicesEmptyTitle,
                    message: l10n.invoicesEmptyMessage,
                    actionLabel: canSell ? l10n.newSaleInvoice : null,
                    onAction: canSell
                        ? () => unawaited(
                            context.pushNamed<Object?>(Routes.newSaleName),
                          )
                        : null,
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
                  currency: currency,
                  showSeller: showSeller,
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
  const new({
    required this.state,
    required this.currency,
    required this.showSeller,
    required this.onOpen,
  });

  final InvoicesListSuccess state;
  final Currency currency;
  final bool showSeller;
  final ValueChanged<InvoiceModel> onOpen;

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
          padding: EdgeInsetsDirectional.only(
            start: KSpacing.s16,
            end: KSpacing.s16,
            bottom: context.navClearance,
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
              currency: currency,
              showSeller: showSeller,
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
