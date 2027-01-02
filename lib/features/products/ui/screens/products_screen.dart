import 'dart:async';

import 'package:dental_warehouse/core/components/app_search_field.dart';
import 'package:dental_warehouse/core/components/app_shell/nav_clearance.dart';
import 'package:dental_warehouse/core/components/box_text_sheet.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/product_card.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/sale_error_text.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_options_model.dart';
import 'package:dental_warehouse/features/products/data/models/catalog_search_model.dart';
import 'package:dental_warehouse/features/products/providers/catalog/catalog_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_filters/catalog_filters_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cart_bar_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cart_quantity_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_filter_sheet_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_product_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/category_chips_bar_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/filter_button_widget.dart';
import 'package:dental_warehouse/features/scan/data/models/scan_request_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Products tab: search, main-category chips with the chosen one's
/// subcategories under them, filter sheet (category, manufacturer, low
/// stock), SYP/USD toggle and the catalog list. Each card shows the prices
/// of the product's price group; never a cost.
class ProductsScreen extends StatelessWidget {
  const new({super.key, this.onOpen});

  /// Opens a product's details by id (wired with the details route).
  final ValueChanged<int>? onOpen;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) {
            final cubit = sl<CatalogCubit>();
            unawaited(cubit.load());
            return cubit;
          },
        ),
        BlocProvider(
          create: (_) {
            final cubit = sl<CatalogFiltersCubit>();
            unawaited(cubit.load());
            return cubit;
          },
        ),
        BlocProvider(
          create: (_) {
            final cubit = sl<CatalogCartCubit>();
            unawaited(cubit.load());
            return cubit;
          },
        ),
      ],
      child: _CatalogView(onOpen: onOpen),
    );
  }
}

class _CatalogView extends StatefulWidget {
  const new({required this.onOpen});

  final ValueChanged<int>? onOpen;

  @override
  State<_CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<_CatalogView> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// What the last photo read, when it did not find the product: offered to
  /// link to the product an admin then picks by name.
  List<String> _photoLines = const [];

  /// A code found opens the product; "بحث بالاسم" comes back to the
  /// search field.
  Future<void> _scan() async {
    final outcome = await context.pushNamed<ScanOutcomeModel>(
      Routes.scanName,
      extra: const ScanRequestModel.catalog(),
    );
    if (!mounted) return;
    _photoLines = outcome?.photoLines ?? const [];
    if (outcome == null) return;
    if (outcome.open case final product?) {
      widget.onOpen?.call(product.id);
    }
    if (outcome.searchByName) _searchFocus.requestFocus();
  }

  /// A product picked from the results of the search by name.
  Future<void> _linkPhoto(ProductModel product) async {
    if (_search.text.trim().isEmpty) return;
    final lines = _photoLines;
    _photoLines = const [];
    await offerBoxTextLink(
      context,
      productId: product.id,
      productName: product.name,
      lines: lines,
      known: product.recognitionTexts,
    );
  }

  Future<void> _open(ProductModel product) async {
    await _linkPhoto(product);
    if (mounted) widget.onOpen?.call(product.id);
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Says once what happened to the invoice, above the invoice bar.
  void _tell(CatalogCartNotice notice) {
    final l10n = context.l10n;
    final text = switch (notice) {
      CatalogCartAdded(:final productName, :final unit) => l10n.cartAdded(
        l10n.itemInUnit(productName, unit),
      ),
      CatalogCartRefused(:final error, :final action) => saleErrorText(
        l10n,
        error,
        action: action,
      ),
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsetsDirectional.only(
            start: KSpacing.s16,
            end: KSpacing.s16,
            bottom: CartBarWidget.heightOf(context) + KSpacing.s8,
          ),
          duration: switch (notice) {
            CatalogCartAdded() => const Duration(seconds: 2),
            CatalogCartRefused() => const Duration(seconds: 4),
          },
          content: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
        ),
      );
  }

  /// The connection is back: a list from the device cache loads again.
  void _refreshCached() {
    if (_cubit.state case CatalogSuccess(:final fromServer) when !fromServer) {
      unawaited(_cubit.refresh());
    }
  }

  CatalogCubit get _cubit => context.read<CatalogCubit>();

  Future<void> _openFilters() async {
    final filters = context.read<CatalogFiltersCubit>();
    await filters.refreshManufacturers();
    if (!mounted) return;
    final options = switch (filters.state) {
      CatalogFiltersSuccess(:final options) => options,
      _ => null,
    };
    if (options == null) return;
    final chosen = await showCatalogFilterSheet(
      context: context,
      options: options,
      current: _cubit.state.query,
    );
    if (chosen != null && mounted) unawaited(_cubit.applyFilters(chosen));
  }

  void _clearAll() {
    _search.clear();
    unawaited(_cubit.clearAll());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = context.watch<CurrencyCubit>().state;
    final filters = context.watch<CatalogFiltersCubit>().state;
    final query = context.select<CatalogCubit, CatalogSearchModel>(
      (c) => c.state.query,
    );
    final options = switch (filters) {
      CatalogFiltersSuccess(:final options) => options,
      _ => null,
    };
    final subcategories =
        options?.subcategoriesOf(query.mainCategoryId) ?? const [];

    final canAdd =
        context.watch<SessionCubit>().state.user?.can(Permission.addProduct) ??
        false;
    final page = Scaffold(
      appBar: AppBar(
        title: Text(l10n.navProducts),
        actions: [
          if (canAdd)
            IconButton(
              tooltip: l10n.addProductTitle,
              icon: const Icon(Icons.add_box_outlined),
              onPressed: () => context.pushNamed(Routes.productNewName),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: KSpacing.s16),
            child: CurrencyToggle(
              selected: currency,
              onChanged: (c) =>
                  unawaited(context.read<CurrencyCubit>().select(c)),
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
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _search,
                    hintText: l10n.catalogSearchHint,
                    focusNode: _searchFocus,
                    onChanged: _cubit.textChanged,
                    onScan: () => unawaited(_scan()),
                  ),
                ),
                const SizedBox(width: KSpacing.s8),
                FilterButtonWidget(
                  count: query.activeFilterCount,
                  onPressed: options == null
                      ? null
                      : () => unawaited(_openFilters()),
                ),
              ],
            ),
          ),
          if (options != null && options.categories.isNotEmpty) ...[
            CategoryChipsBarWidget(
              categories: options.categories,
              selected: query.mainCategoryId,
              onSelected: (id) => unawaited(_cubit.selectCategory(id)),
            ),
            if (subcategories.isNotEmpty) ...[
              const SizedBox(height: KSpacing.s8),
              CategoryChipsBarWidget(
                // Another main category starts its row from "الكل".
                key: ValueKey(query.mainCategoryId),
                categories: subcategories,
                selected: query.subcategoryId,
                onSelected: (id) => unawaited(_cubit.selectSubcategory(id)),
              ),
            ],
            const SizedBox(height: KSpacing.s12),
          ],
          Expanded(
            child: _WithCartBar(
              child: BlocBuilder<CatalogCubit, CatalogState>(
                builder: (context, state) => switch (state) {
                  CatalogInitial() || CatalogLoading() => const _Skeleton(),
                  CatalogEmpty(:final query)
                      when query.text.isEmpty && query.activeFilterCount == 0 =>
                    _centered(
                      EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: l10n.catalogEmptyTitle,
                        message: l10n.catalogEmptyMessage,
                      ),
                    ),
                  CatalogEmpty() => _centered(
                    EmptyState(
                      icon: Icons.search_off_rounded,
                      title: l10n.catalogNoResultsTitle,
                      message: l10n.catalogNoResultsMessage,
                      actionLabel: l10n.clearFilters,
                      onAction: _clearAll,
                    ),
                  ),
                  CatalogFailure(:final error)
                      when error.type == ApiErrorType.network =>
                    _centered(ErrorState.offline(onRetry: _cubit.load)),
                  CatalogFailure(:final error) => _centered(
                    ErrorState(
                      title: l10n.catalogLoadError,
                      message: l10n.errorMessage(error),
                      onRetry: _cubit.load,
                    ),
                  ),
                  final CatalogSuccess s => _ProductList(
                    state: s,
                    currency: currency,
                    options: options,
                    onOpen: widget.onOpen == null
                        ? null
                        : (p) => unawaited(_open(p)),
                    onAdded: (p) => unawaited(_linkPhoto(p)),
                  ),
                },
              ),
            ),
          ),
        ],
      ),
    );
    return MultiBlocListener(
      listeners: [
        BlocListener<CatalogCartCubit, CatalogCartState>(
          listenWhen: (before, now) =>
              now.notice != null && now.notice != before.notice,
          listener: (_, cart) {
            if (cart.notice case final notice?) _tell(notice);
          },
        ),
        BlocListener<CatalogCartCubit, CatalogCartState>(
          listenWhen: (before, now) => !before.canEdit && now.canEdit,
          listener: (_, _) => _refreshCached(),
        ),
      ],
      child: page,
    );
  }
}

/// [child] with the open invoice floating above the bottom nav, once it has
/// a product.
class _WithCartBar extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CatalogCartCubit>().state;
    final invoice = cart.invoice;
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (invoice != null && cart.productCount > 0)
          PositionedDirectional(
            start: KSpacing.s16,
            end: KSpacing.s16,
            bottom: MediaQuery.paddingOf(context).bottom,
            child: CartBarWidget(
              productCount: cart.productCount,
              total: invoice.totals.adjusted.inCurrency(
                context.watch<CurrencyCubit>().state,
              ),
              onOpen: () => context.pushNamed(
                Routes.newSaleName,
                queryParameters: {Routes.resumeSale: 'true'},
              ),
            ),
          ),
      ],
    );
  }
}

class _ProductList extends StatelessWidget {
  const new({
    required this.state,
    required this.currency,
    required this.options,
    required this.onOpen,
    required this.onAdded,
  });

  final CatalogSuccess state;
  final Currency currency;
  final CatalogOptionsModel? options;
  final ValueChanged<ProductModel>? onOpen;
  final ValueChanged<ProductModel> onAdded;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CatalogCubit>();
    final products = state.products;
    final (cartEditable, hasBar) = context
        .select<CatalogCartCubit, (bool, bool)>(
          (c) => (c.state.canEdit, c.state.productCount > 0),
        );
    final notices = <Widget>[
      if (!cartEditable && state.fromServer)
        StatusBanner.offline(
          message: l10n.saleOfflineReadOnly,
          onRetry: context.read<CatalogCartCubit>().reconnect,
        ),
      if (state.staleError case final error?
          when error.type == ApiErrorType.network)
        StatusBanner.offline(onRetry: cubit.refresh)
      else if (state.staleError case final error?)
        StatusBanner(message: l10n.errorMessage(error), onRetry: cubit.refresh)
      else if (state.cachedAt case final at?)
        StatusBanner.offline(
          message: l10n.cachedCatalogNote(_time(context, at)),
          onRetry: cubit.refresh,
        ),
      if (state.unreadable > 0)
        StatusBanner.notice(message: l10n.catalogUnreadable(state.unreadable)),
    ];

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
            bottom:
                context.navClearance +
                (hasBar ? CartBarWidget.heightOf(context) : 0),
          ),
          itemCount: notices.length + products.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: KSpacing.s8),
          itemBuilder: (context, i) {
            if (i < notices.length) return notices[i];
            final index = i - notices.length;
            if (index == products.length) {
              // Built only when the end of the list is near: a list too
              // short to scroll still loads its next page.
              if (state.hasMore &&
                  !state.loadingMore &&
                  state.staleError == null) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => unawaited(cubit.loadMore()),
                );
              }
              return state.loadingMore
                  ? const Padding(
                      padding: EdgeInsetsDirectional.all(KSpacing.s16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : const SizedBox.shrink();
            }
            final p = products[index];
            final open = onOpen;
            return BlocSelector<CatalogCartCubit, CatalogCartState, bool>(
              selector: (cart) => cart.soldOut.contains(p.id),
              builder: (_, soldOut) => CatalogProductCardWidget(
                product: p,
                currency: currency,
                // The same tint as on the details page.
                tintIndex: p.category.id,
                onTap: open == null ? null : () => open(p),
                action: CartQuantityWidget(
                  product: p,
                  enabled: state.fromServer,
                  onAdded: () => onAdded(p),
                ),
                soldOut: soldOut,
              ),
            );
          },
        ),
      ),
    );
  }

  static String _time(BuildContext context, DateTime at) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()));
}

class _Skeleton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => ListView.separated(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsetsDirectional.symmetric(horizontal: KSpacing.s16),
    itemCount: 5,
    separatorBuilder: (_, _) => const SizedBox(height: KSpacing.s8),
    itemBuilder: (_, _) => ProductCard.skeleton,
  );
}

Widget _centered(Widget child) =>
    CenteredScroll(bottomPadding: KSpacing.bottomNavClearance, child: child);
