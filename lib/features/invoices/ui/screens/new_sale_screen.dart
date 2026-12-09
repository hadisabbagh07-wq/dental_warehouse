import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/scan_button.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/restored_draft_banner_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_header_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_line_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_search_results_widget.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by the "+" action: builds a sale. The draft is kept on the
/// device on every change and restored after a restart.
class NewSaleScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user;
    // The route guard only opens this screen for a signed-in seller.
    if (user == null) return const SizedBox.shrink();
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) {
            final cubit = sl<SaleDraftCubit>(
              param1: (user: user.id, permissions: user.permissions),
            );
            unawaited(cubit.start());
            return cubit;
          },
        ),
        BlocProvider(create: (_) => sl<SaleProductSearchCubit>()),
      ],
      child: const _SaleView(),
    );
  }
}

class _SaleView extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleDraftCubit>();
    final state = context.watch<SaleDraftCubit>().state;
    final body = switch (state) {
      SaleDraftStarting() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      SaleDraftFailure(:final error) when error.type == ApiErrorType.network =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.start)),
      SaleDraftFailure() => CenteredScroll(
        child: ErrorState(
          title: l10n.saleRateErrorTitle,
          message: l10n.saleRateErrorMessage,
          onRetry: cubit.start,
        ),
      ),
      final SaleDraftReady s => _SaleBody(state: s),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newSaleInvoice)),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: switch (state) {
        SaleDraftReady(:final totals) => SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KSpacing.s16,
              KSpacing.s8,
              KSpacing.s16,
              KSpacing.s12,
            ),
            child: AppButton(
              label: l10n.saveAndPrint,
              icon: Icons.print_outlined,
              expand: true,
              // The payment sheet opens from here (next slice).
              onPressed: totals.isValid ? () {} : null,
            ),
          ),
        ),
        _ => null,
      },
    );
  }
}

class _SaleBody extends StatefulWidget {
  const new({required this.state});

  final SaleDraftReady state;

  @override
  State<_SaleBody> createState() => _SaleBodyState();
}

class _SaleBodyState extends State<_SaleBody> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add(ProductModel product) {
    unawaited(context.read<SaleDraftCubit>().addProduct(product));
    _search.clear();
    context.read<SaleProductSearchCubit>().clear();
  }

  Future<void> _confirmStartNew() async {
    final l10n = context.l10n;
    final discard = await showConfirmDialog(
      context: context,
      title: l10n.discardSaleTitle,
      message: l10n.discardSaleMessage,
      confirmLabel: l10n.discardSaleConfirm,
      cancelLabel: l10n.keepSale,
    );
    if (!discard || !mounted) return;
    _search.clear();
    context.read<SaleProductSearchCubit>().clear();
    await context.read<SaleDraftCubit>().discardAndStartNew();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleDraftCubit>();
    final search = context.watch<SaleProductSearchCubit>().state;
    final s = widget.state;
    final draft = s.draft;
    final totals = s.totals;
    const formatter = MoneyFormatter();
    const gap = SizedBox(height: KSpacing.s16);

    return ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        if (s.rateFromCache) ...[
          StatusBanner.offline(message: l10n.saleOfflineRate),
          gap,
        ],
        if (s.restored) ...[
          RestoredDraftBannerWidget(
            onStartNew: () => unawaited(_confirmStartNew()),
            onDismiss: cubit.dismissRestored,
          ),
          gap,
        ],
        SaleHeaderWidget(
          currency: draft.currency,
          tier: draft.tier,
          customer: draft.customer,
          onCurrency: (c) => unawaited(cubit.setCurrency(c)),
          onTier: (t) => unawaited(cubit.setTier(t)),
        ),
        gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppSearchField(
                controller: _search,
                hintText: l10n.saleSearchHint,
                onChanged: context.read<SaleProductSearchCubit>().textChanged,
              ),
            ),
            const SizedBox(width: KSpacing.s8),
            Column(
              children: [
                // The camera arrives in Phase 5.
                const ScanButton(onPressed: null),
                Text(
                  l10n.scanSoon,
                  style: context.typo.label.copyWith(
                    color: context.colors.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
        gap,
        if (search is! SaleSearchIdle)
          SaleSearchResultsWidget(
            state: search,
            currency: draft.currency,
            tier: draft.tier,
            rate: draft.rate,
            onAdd: _add,
            onRetry: () =>
                unawaited(context.read<SaleProductSearchCubit>().retry()),
          )
        else if (draft.lines.isEmpty)
          EmptyState(
            icon: Icons.point_of_sale_rounded,
            title: l10n.saleEmptyTitle,
            message: l10n.saleEmptyMessage,
          )
        else ...[
          SectionHeader(title: l10n.saleLinesTitle),
          const SizedBox(height: KSpacing.s8),
          for (final (i, line) in draft.lines.indexed) ...[
            SaleLineWidget(
              key: ValueKey(line.productId),
              line: line,
              priced: totals.lines[i],
              onQuantity: (q) =>
                  unawaited(cubit.setQuantity(line.productId, q)),
              onPrice: (p) => unawaited(cubit.setPrice(line.productId, p)),
              onRemove: () => unawaited(cubit.removeLine(line.productId)),
            ),
            const SizedBox(height: KSpacing.s12),
          ],
          const SizedBox(height: KSpacing.s4),
          HeroSummaryCard(
            title: l10n.saleTotal,
            amount: totals.total,
            icon: Icons.receipt_long_rounded,
            subtitle: l10n.saleEquivalentAndRate(
              formatter.format(totals.equivalent),
              formatter.rate(draft.rate),
            ),
          ),
        ],
      ],
    );
  }
}
