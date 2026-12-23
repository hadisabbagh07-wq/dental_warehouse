import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/purchases/data/models/purchase_model.dart';
import 'package:dental_warehouse/features/purchases/providers/purchases_list/purchases_list_cubit.dart';
import 'package:dental_warehouse/features/purchases/ui/widgets/purchase_row_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "فواتير الشراء" (admin, `Permission.managePurchases`), newest first,
/// with a search and "فاتورة شراء جديدة". No amounts anywhere.
class PurchasesScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<PurchasesListCubit>();
      unawaited(cubit.load());
      return cubit;
    },
    child: const _PurchasesView(),
  );
}

class _PurchasesView extends StatefulWidget {
  const new();

  @override
  State<_PurchasesView> createState() => _PurchasesViewState();
}

class _PurchasesViewState extends State<_PurchasesView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  PurchasesListCubit get _cubit => context.read<PurchasesListCubit>();

  void _clearSearch() {
    _search.clear();
    _cubit.searchChanged('');
  }

  /// A saved purchase comes back as its id: the list reloads and the
  /// purchase opens.
  Future<void> _new() async {
    final id = await context.pushNamed<Object?>(Routes.newPurchaseName);
    if (!mounted) return;
    unawaited(_cubit.load());
    if (id is int) {
      unawaited(
        context.pushNamed<Object?>(
          Routes.purchaseDetailsName,
          pathParameters: {'id': '$id'},
        ),
      );
    }
  }

  void _open(PurchaseModel p) => unawaited(
    context.pushNamed<Object?>(
      Routes.purchaseDetailsName,
      pathParameters: {'id': '${p.id}'},
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = _cubit;
    Widget centered(Widget child) => CenteredScroll(child: child);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.purchasesTitle)),
      body: SafeArea(
        top: false,
        child: Column(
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
                hintText: l10n.purchasesSearchHint,
                onChanged: cubit.searchChanged,
              ),
            ),
            Expanded(
              child: BlocBuilder<PurchasesListCubit, PurchasesListState>(
                builder: (context, state) => switch (state) {
                  PurchasesListLoading() => const Padding(
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: KSpacing.s16,
                    ),
                    child: LoadingSkeleton(),
                  ),
                  PurchasesListEmpty(:final search) when search.isNotEmpty =>
                    centered(
                      EmptyState(
                        icon: Icons.search_off_rounded,
                        title: l10n.purchasesNoResultsTitle,
                        message: l10n.purchasesNoResultsMessage,
                        actionLabel: l10n.clearSearchAction,
                        onAction: _clearSearch,
                      ),
                    ),
                  PurchasesListEmpty() => centered(
                    EmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: l10n.purchasesEmptyTitle,
                      message: l10n.purchasesEmptyMessage,
                      actionLabel: l10n.newPurchaseInvoice,
                      onAction: () => unawaited(_new()),
                    ),
                  ),
                  PurchasesListFailure(:final error)
                      when error.type == ApiErrorType.network =>
                    centered(ErrorState.offline(onRetry: cubit.load)),
                  // The backend deploy is older than v12: no such endpoint.
                  PurchasesListFailure(:final error)
                      when error.type == ApiErrorType.notFound =>
                    centered(
                      ErrorState(
                        title: l10n.purchasesUnavailable,
                        onRetry: cubit.load,
                      ),
                    ),
                  PurchasesListFailure(:final error) => centered(
                    ErrorState(
                      title: l10n.purchasesLoadError,
                      message: l10n.errorMessage(error),
                      onRetry: cubit.load,
                    ),
                  ),
                  final PurchasesListSuccess s => _List(
                    state: s,
                    onOpen: _open,
                  ),
                },
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: BorderDirectional(
                  top: BorderSide(color: context.colors.border),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(KSpacing.s16),
                child: AppButton(
                  label: l10n.newPurchaseInvoice,
                  icon: Icons.add_rounded,
                  expand: true,
                  onPressed: () => unawaited(_new()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const new({required this.state, required this.onOpen});

  final PurchasesListSuccess state;
  final ValueChanged<PurchaseModel> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PurchasesListCubit>();
    final stale = state.staleError;
    final rows = state.purchases;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < KSpacing.minTouchTarget * 4) {
          unawaited(cubit.loadMore());
        }
        return false;
      },
      child: ListView.separated(
        padding: const EdgeInsetsDirectional.fromSTEB(
          KSpacing.s16,
          0,
          KSpacing.s16,
          KSpacing.s16,
        ),
        itemCount: rows.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: KSpacing.s12),
        itemBuilder: (context, i) {
          if (i < rows.length) {
            final p = rows[i];
            return PurchaseRowWidget(purchase: p, onTap: () => onOpen(p));
          }
          if (stale != null) {
            return stale.type == ApiErrorType.network
                ? const StatusBanner.offline()
                : StatusBanner(message: l10n.errorMessage(stale));
          }
          return state.loadingMore
              ? const LoadingSkeleton(count: 1)
              : const SizedBox.shrink();
        },
      ),
    );
  }
}
