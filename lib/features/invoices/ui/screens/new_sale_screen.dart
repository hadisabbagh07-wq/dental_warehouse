import 'dart:async';

import 'package:dental_warehouse/core/components/app_bottom_sheet.dart';
import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/box_text_sheet.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/hero_summary_card.dart';
import 'package:dental_warehouse/core/components/loading_skeleton.dart';
import 'package:dental_warehouse/core/components/section_header.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/unit_picker_sheet.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/l10n/sale_error_text.dart';
import 'package:dental_warehouse/core/logic/business/money/money_value.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/business/pricing/discount_warning.dart';
import 'package:dental_warehouse/core/logic/network/api_codes.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/money_formatter.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_checkout/sale_checkout_cubit.dart';
import 'package:dental_warehouse/features/invoices/providers/sale_product_search/sale_product_search_cubit.dart';
import 'package:dental_warehouse/features/invoices/ui/screens/receipt_screen.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/cancel_draft_dialog_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/customer_picker_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/line_unit_choice.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/open_sale_choice_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/payment_sheet_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_header_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_line_widget.dart';
import 'package:dental_warehouse/features/invoices/ui/widgets/sale_search_results_widget.dart';
import 'package:dental_warehouse/features/products/data/models/product_hits_model.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Opened by the "+" action: the sale as a server draft. Every change is
/// sent to the server and the screen shows the draft it answers with; the
/// device keeps only the draft id, so a restart reopens the same sale.
///
/// A sale left unfinished is offered first ([OpenSaleChoiceWidget]).
/// [resume] opens it at once: the seller tapped that sale itself.
class NewSaleScreen extends StatelessWidget {
  const new({this.resume = false, super.key});

  final bool resume;

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user;
    // The route guard only opens this screen for a signed-in seller.
    if (user == null) return const SizedBox.shrink();
    final shown = context.read<CurrencyCubit>().state;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<SaleProductSearchCubit>()),
        BlocProvider(
          create: (_) => sl<SaleCheckoutCubit>(param1: MoneyCurrency.of(shown)),
        ),
      ],
      child: _SaleView(resume: resume),
    );
  }
}

class _SaleView extends StatefulWidget {
  const new({required this.resume});

  final bool resume;

  @override
  State<_SaleView> createState() => _SaleViewState();
}

class _SaleViewState extends State<_SaleView> {
  bool _finished = false;

  /// The seller is in the sale: they continued the open one, or it was empty
  /// when it was shown.
  late bool _entered = widget.resume;

  /// What the screen last showed: it stays while the receipt slides in,
  /// after the draft is done.
  SaleDraftState? _shown;

  @override
  void initState() {
    super.initState();
    // After the first frame: the draft is app-wide, so its other listeners
    // must not be told while this screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<SaleDraftCubit>().open());
    });
  }

  Future<void> _openPayment() async {
    final draft = context.read<SaleDraftCubit>();
    final checkout = context.read<SaleCheckoutCubit>();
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
    if (checkout.state.saved case final saved?) {
      await _showReceipt((
        invoice: saved,
        currency: checkout.state.receiptCurrency,
        reason: checkout.state.printAfter
            ? ReceiptReason.savedAndPrint
            : ReceiptReason.savedOnly,
      ));
    } else if (checkout.state.error?.code == ApiCodes.draftNotFound) {
      // The sheet closed because the server no longer has the draft.
      checkout.dismissError();
      await draft.reload();
    }
  }

  /// The picker, from the customer chip or the payment sheet: both change
  /// the draft's customer. [from] is where the picker opens.
  Future<void> _chooseCustomer(BuildContext from, SaleDraftCubit draft) async {
    final picked = await showCustomerPicker(from);
    if (picked == null || !from.mounted) return;
    if (picked.add) return await _addCustomer(from, draft);
    if (picked.customer case final customer?) {
      await draft.setCustomer(customer);
    }
  }

  /// The add-customer page returns the customer it created.
  Future<void> _addCustomer(BuildContext from, SaleDraftCubit draft) async {
    final created = await from.pushNamed<CustomerModel>(Routes.customerNewName);
    if (created != null) await draft.setCustomer(created);
  }

  /// The sale is finalized: the draft is done and the receipt replaces
  /// this screen. Runs once.
  Future<void> _showReceipt(SaleReceipt receipt) async {
    if (_finished) return;
    _finished = true;
    await context.read<SaleDraftCubit>().finished();
    if (!mounted) return;
    context.pushReplacementNamed(
      Routes.saleReceiptName,
      pathParameters: {'id': '${receipt.invoice.id}'},
      extra: receipt,
    );
  }

  Future<void> _confirmStartNew() async {
    final cancel = await showCancelDraftDialog(context);
    if (cancel == null || !mounted) return;
    context.read<SaleProductSearchCubit>().clear();
    await context.read<SaleDraftCubit>().discardAndStartNew(
      reason: cancel.reason,
    );
  }

  /// The draft expired: a new one opens only when the seller asks.
  void _startAfterExpiry() {
    context.read<SaleProductSearchCubit>().clear();
    unawaited(context.read<SaleDraftCubit>().start());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleDraftCubit>();
    final live = context.watch<SaleDraftCubit>().state;
    final state = _finished ? _shown ?? live : live;
    _shown = state;
    if (state is SaleDraftReady && state.invoice.items.isEmpty) _entered = true;
    final body = switch (state) {
      SaleDraftNone() || SaleDraftStarting() => const Padding(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: LoadingSkeleton(count: 3),
      ),
      SaleDraftExpired() => CenteredScroll(
        child: EmptyState(
          icon: Icons.timer_off_outlined,
          title: l10n.saleExpiredTitle,
          message: l10n.saleExpiredMessage,
          actionLabel: l10n.newInvoice,
          onAction: _startAfterExpiry,
        ),
      ),
      SaleDraftFailure(:final error)
          when error.type == ApiErrorType.network ||
              error.type == ApiErrorType.timeout =>
        CenteredScroll(child: ErrorState.offline(onRetry: cubit.open)),
      SaleDraftFailure() => CenteredScroll(
        child: ErrorState(
          title: l10n.saleOpenErrorTitle,
          message: l10n.saleOpenErrorMessage,
          onRetry: cubit.open,
        ),
      ),
      final SaleDraftReady s when !_entered => _OpenSale(
        state: s,
        onContinue: () => setState(() => _entered = true),
        onCancel: () => unawaited(_confirmStartNew()),
      ),
      final SaleDraftReady s => _SaleBody(
        state: s,
        onCustomer: () => unawaited(_chooseCustomer(context, cubit)),
      ),
    };
    final ready = switch (state) {
      final SaleDraftReady s when _entered => s,
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.newSaleInvoice),
        actions: [
          if (ready != null &&
              ready.invoice.items.isNotEmpty &&
              (context.watch<SessionCubit>().state.user?.can(
                    Permission.cancelDraft,
                  ) ??
                  false))
            IconButton(
              tooltip: l10n.newInvoice,
              onPressed: ready.canEdit
                  ? () => unawaited(_confirmStartNew())
                  : null,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
        ],
      ),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: ready == null || ready.invoice.items.isEmpty
          ? null
          : SafeArea(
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
                  onPressed: ready.canEdit
                      ? () => unawaited(_openPayment())
                      : null,
                ),
              ),
            ),
    );
  }
}

/// Why the last change was refused, or that the sale is read-only.
Widget? _bannerOf(BuildContext context, SaleDraftReady s) {
  final l10n = context.l10n;
  if (s.offline) {
    return StatusBanner.offline(
      message: l10n.saleOfflineReadOnly,
      onRetry: () => unawaited(context.read<SaleDraftCubit>().reload()),
    );
  }
  return switch (s.error) {
    final error? => StatusBanner(
      message: saleErrorText(l10n, error, action: s.failedAction),
    ),
    null => null,
  };
}

/// The unfinished sale, to continue or to cancel.
class _OpenSale extends StatelessWidget {
  const new({
    required this.state,
    required this.onContinue,
    required this.onCancel,
  });

  final SaleDraftReady state;
  final VoidCallback onContinue;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsetsDirectional.all(KSpacing.s16),
    children: [
      if (_bannerOf(context, state) case final banner?) ...[
        banner,
        const SizedBox(height: KSpacing.s16),
      ],
      OpenSaleChoiceWidget(
        sale: state.invoice,
        currency: context.watch<CurrencyCubit>().state,
        onContinue: state.busy ? null : onContinue,
        onCancel: state.canEdit ? onCancel : null,
      ),
    ],
  );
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

  /// What the last photo read, when it did not find the product: offered to
  /// link to the product an admin then picks by name.
  List<String> _photoLines = const [];

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// The scanner adds to this sale as it reads; "بحث بالاسم" comes back to
  /// the search field.
  Future<void> _scan() async {
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.sale(),
    );
    if (!mounted) return;
    _photoLines = outcome?.photoLines ?? const [];
    if (outcome?.searchByName ?? false) {
      _searchFocus.requestFocus();
    }
  }

  /// A product with several units asks which one first.
  Future<void> _add(ProductHit hit) async {
    final cubit = context.read<SaleDraftCubit>();
    var unit = hit.units.firstOrNull;
    if (hit.units.length > 1) {
      unit = await showUnitPicker(
        context,
        UnitChoice(
          name: hit.name,
          units: hit.units,
          labels: hit.priceLabels,
          available: hit.stockQuantity,
          breakdown: hit.stockBreakdown,
        ),
        currency: context.read<CurrencyCubit>().state,
      );
      if (unit == null || !mounted) return;
    }
    unawaited(
      cubit.addProduct(
        hit.id,
        tier: unit == null ? hit.startTier : unit.startTier,
        unit: unit,
      ),
    );
    _search.clear();
    context.read<SaleProductSearchCubit>().clear();
    final lines = _photoLines;
    _photoLines = const [];
    await offerBoxTextLink(
      context,
      productId: hit.id,
      productName: hit.name,
      lines: lines,
    );
  }

  /// The line's unit button: the product is read again, so the units, their
  /// prices and the stock are the server's of now.
  Future<void> _changeUnit(InvoiceItemModel item) async {
    final cubit = context.read<SaleDraftCubit>();
    final product = await cubit.productOf(item.id);
    if (product == null || !mounted) return;
    final unit = await showUnitPicker(
      context,
      unitChoiceOfLine(product, item),
      currency: context.read<CurrencyCubit>().state,
    );
    if (unit == null || !mounted || unit.id == item.productUnitId) return;
    await cubit.setLineUnit(item.id, unit);
  }

  /// An admin's new unit price. Below the lowest price the product allows
  /// it is not sent; more than 25% below the list price asks first ("خصم
  /// كبير"). "تعديل" keeps the price field open.
  Future<bool> _setPrice(InvoiceItemModel item, MoneyValue price) async {
    final cubit = context.read<SaleDraftCubit>();
    final warning = await cubit.priceWarningFor(item, price);
    if (!mounted) return false;
    if (warning != null && !await _confirmPrice(item, warning)) return false;
    unawaited(cubit.setPrice(item.id, price));
    return true;
  }

  /// Whether the price is sent despite [warning].
  Future<bool> _confirmPrice(
    InvoiceItemModel item,
    PriceWarning warning,
  ) async {
    final l10n = context.l10n;
    final priceName = l10n.tierInSentence(
      item.priceLabels,
      item.priceTier ?? PriceTier.first,
    );
    switch (warning) {
      case BelowMinPrice(:final min, :final maxPercent):
        await showConfirmDialog(
          context: context,
          title: l10n.belowMinPriceTitle,
          message: l10n.belowMinPriceMessage(
            priceName,
            maxPercent == maxPercent.truncate()
                ? '${maxPercent.truncate()}'
                : '$maxPercent',
            const MoneyFormatter().formatLowestInText(min),
          ),
          confirmLabel: l10n.largeDiscountEdit,
          confirmIcon: null,
          confirmVariant: AppButtonVariant.primary,
        );
        return false;
      case LargeDiscount(:final percent):
        return await showConfirmDialog(
          context: context,
          title: l10n.largeDiscountTitle,
          message: l10n.largeDiscountMessage(priceName, percent),
          confirmLabel: l10n.largeDiscountConfirm,
          cancelLabel: l10n.largeDiscountEdit,
          confirmIcon: null,
          confirmVariant: AppButtonVariant.primary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<SaleDraftCubit>();
    final search = context.watch<SaleProductSearchCubit>().state;
    final currency = context.watch<CurrencyCubit>().state;
    final s = widget.state;
    final invoice = s.invoice;
    final editable = s.canEdit;
    final canEditPrices =
        context.watch<SessionCubit>().state.user?.can(Permission.editPrices) ??
        false;
    const formatter = MoneyFormatter();
    const gap = SizedBox(height: KSpacing.s16);

    // Above the list, so a refused change is seen however far the seller
    // scrolled.
    final banner = _bannerOf(context, s);
    final list = ListView(
      padding: const EdgeInsetsDirectional.all(KSpacing.s16),
      children: [
        SaleHeaderWidget(
          currency: currency,
          customer: invoice.customer,
          expiresAt: invoice.expiresAt,
          onCustomer: editable ? widget.onCustomer : null,
          onCurrency: (c) => unawaited(context.read<CurrencyCubit>().select(c)),
        ),
        gap,
        AppSearchField(
          controller: _search,
          focusNode: _searchFocus,
          hintText: l10n.saleSearchHint,
          enabled: editable,
          scanEnabled: editable,
          onChanged: (text) =>
              context.read<SaleProductSearchCubit>().textChanged(text),
          onScan: () => unawaited(_scan()),
        ),
        gap,
        if (search is! SaleSearchIdle)
          SaleSearchResultsWidget(
            state: search,
            currency: currency,
            onAdd: (hit) => unawaited(_add(hit)),
            onRetry: () =>
                unawaited(context.read<SaleProductSearchCubit>().retry()),
          )
        else if (invoice.items.isEmpty)
          EmptyState(
            icon: Icons.point_of_sale_rounded,
            title: l10n.saleEmptyTitle,
            message: l10n.saleEmptyMessage,
          )
        else ...[
          SectionHeader(title: l10n.saleLinesTitle),
          const SizedBox(height: KSpacing.s8),
          for (final item in invoice.items) ...[
            SaleLineWidget(
              key: ValueKey(item.id),
              item: item,
              currency: currency,
              enabled: editable,
              soldOut: s.soldOut.contains(item.productId),
              onQuantity: (q) => unawaited(cubit.setQuantity(item.id, q)),
              onPrice: canEditPrices ? (p) => _setPrice(item, p) : null,
              onRemove: () => unawaited(cubit.removeItem(item.id)),
              onTier: (t) => unawaited(cubit.setLineTier(item.id, t)),
              onUnit: () => unawaited(_changeUnit(item)),
            ),
            const SizedBox(height: KSpacing.s12),
          ],
          const SizedBox(height: KSpacing.s4),
          HeroSummaryCard.value(
            title: l10n.saleTotal,
            value: invoice.totals.adjusted.inCurrency(currency),
            icon: Icons.receipt_long_rounded,
            subtitle: l10n.saleEquivalentAndRate(
              formatter.formatValue(
                invoice.totals.adjusted.inCurrency(currency.other),
              ),
              formatter.rateValue(invoice.exchangeRate),
            ),
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              KSpacing.s16,
              KSpacing.s16,
              KSpacing.s16,
              0,
            ),
            child: banner,
          ),
        Expanded(child: list),
      ],
    );
  }
}
