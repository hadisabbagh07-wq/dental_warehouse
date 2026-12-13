import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/customer_picker_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/restored_draft_banner_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_header_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_line_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_search_results_widget.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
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
        BlocProvider(create: (_) => sl<SaleCheckoutCubit>()),
      ],
      child: const _SaleView(),
    );
  }
}

class _SaleView extends StatefulWidget {
  const new();

  @override
  State<_SaleView> createState() => _SaleViewState();
}

class _SaleViewState extends State<_SaleView> {
  bool _sheetOpen = false;
  bool _finished = false;

  Future<void> _openPayment() async {
    final draft = context.read<SaleDraftCubit>();
    final checkout = context.read<SaleCheckoutCubit>();
    if (draft.state case SaleDraftReady(:final draft, :final totals)) {
      unawaited(checkout.update(draft, totals));
    }
    _sheetOpen = true;
    await showAppSheet<void>(
      context: context,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: draft),
          BlocProvider.value(value: checkout),
        ],
        child: Builder(
          builder: (sheet) => PaymentSheetWidget(
            onChooseCustomer: () => unawaited(_chooseCustomer(sheet, draft)),
            onAddCustomer: () => unawaited(_addCustomer(sheet, draft)),
          ),
        ),
      ),
    );
    _sheetOpen = false;
    if (checkout.state.saved case final saved?) await _showReceipt(saved);
  }

  /// The picker, from the customer chip or the payment sheet: both edit
  /// the draft's customer. [from] is where the picker opens.
  Future<void> _chooseCustomer(BuildContext from, SaleDraftCubit draft) async {
    final picked = await showCustomerPicker(from);
    if (picked == null || !from.mounted) return;
    if (picked.add) return await _addCustomer(from, draft);
    await draft.setCustomer(picked.customer);
  }

  /// D7: the add-customer page returns the customer it created.
  Future<void> _addCustomer(BuildContext from, SaleDraftCubit draft) async {
    final created = await from.pushNamed<CustomerModel>(Routes.customerNewName);
    if (created != null) {
      await draft.setCustomer(
        InvoiceCustomerModel(id: created.id, name: created.name),
      );
    }
  }

  /// The sale is saved: the draft is done and the receipt replaces this
  /// screen. Runs once, whether the sheet was open or not.
  Future<void> _showReceipt(SaleInvoiceModel invoice) async {
    if (_finished) return;
    _finished = true;
    await context.read<SaleDraftCubit>().finish();
    if (!mounted) return;
    context.pushReplacementNamed(
      Routes.saleReceiptName,
      pathParameters: {'id': '${invoice.id.value}'},
      extra: invoice,
    );
  }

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
      final SaleDraftReady s => _SaleBody(
        state: s,
        onCustomer: () => unawaited(_chooseCustomer(context, cubit)),
      ),
    };
    return MultiBlocListener(
      listeners: [
        // The payment sheet always prices the draft as it is now.
        BlocListener<SaleDraftCubit, SaleDraftState>(
          listener: (context, s) {
            if (s case SaleDraftReady(:final draft, :final totals)) {
              unawaited(
                context.read<SaleCheckoutCubit>().update(draft, totals),
              );
            }
          },
        ),
        BlocListener<SaleCheckoutCubit, SaleCheckoutState>(
          listenWhen: (a, b) =>
              a.rejection != b.rejection ||
              (a.saved == null && b.saved != null),
          listener: (context, s) {
            if (s.saved case final saved?) {
              // The sheet closes itself; the receipt opens after it.
              if (!_sheetOpen) unawaited(_showReceipt(saved));
              return;
            }
            if (s.rejection case final rejection?) {
              cubit.markRejected(rejection);
            }
          },
        ),
      ],
      child: Scaffold(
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
                onPressed: totals.isValid
                    ? () => unawaited(_openPayment())
                    : null,
              ),
            ),
          ),
          _ => null,
        },
      ),
    );
  }
}

class _SaleBody extends StatefulWidget {
  const new({required this.state, required this.onCustomer});

  final SaleDraftReady state;

  /// The customer chip: pick, change or add the customer.
  final VoidCallback onCustomer;

  @override
  State<_SaleBody> createState() => _SaleBodyState();
}

class _SaleBodyState extends State<_SaleBody> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// The scanner adds what it read when it closes; "بحث بالاسم" comes
  /// back to the search field.
  Future<void> _scan() async {
    final cubit = context.read<SaleDraftCubit>();
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: ScanRequestModel.sale(
        inCart: {
          for (final l in widget.state.draft.lines)
            l.productId.value: l.quantity,
        },
      ),
    );
    if (outcome == null || !mounted) return;
    for (final line in outcome.added) {
      await cubit.addScanned(line.product.id, quantity: line.quantity);
    }
    if (outcome.searchByName && mounted) _searchFocus.requestFocus();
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
          onCustomer: widget.onCustomer,
          onCurrency: (c) => unawaited(cubit.setCurrency(c)),
          onTier: (t) => unawaited(cubit.setTier(t)),
        ),
        gap,
        AppSearchField(
          controller: _search,
          focusNode: _searchFocus,
          hintText: l10n.saleSearchHint,
          onChanged: context.read<SaleProductSearchCubit>().textChanged,
          onScan: () => unawaited(_scan()),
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
              rejected: s.rejection?.lines[i] ?? const {},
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
