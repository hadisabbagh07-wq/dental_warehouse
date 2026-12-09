import 'dart:async';

import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_tier.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/exchange_rate/exchange_rate_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/data/models/product_model.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/ui/widgets/catalog_product_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/code_line_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/cost_price_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_details_header_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_details_skeleton_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/tier_price_card_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One product: photo placeholder, name, brand and category, one card per
/// price tier the user may see (wholesale only with `viewWholesalePrice`),
/// stock, barcode and SKU. Opens inside the Products tab, so going back
/// keeps the catalog's scroll position and filters.
class ProductDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final ProductId id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = sl<ProductDetailsCubit>(param1: id);
      unawaited(cubit.load());
      return cubit;
    },
    child: const _DetailsView(),
  );
}

class _DetailsView extends StatefulWidget {
  const new();

  @override
  State<_DetailsView> createState() => _DetailsViewState();
}

class _DetailsViewState extends State<_DetailsView> {
  /// Hides the cost price when the app goes to the background.
  late final AppLifecycleListener _lifecycle;

  void _hideCost() => context.read<ProductDetailsCubit>().hideCost();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab is shown: this page stays alive (offstage, tickers off),
    // so the cost price is hidden for when the user comes back.
    if (!TickerMode.valuesOf(context).enabled) _hideCost();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (s) {
        if (s != AppLifecycleState.resumed) _hideCost();
      },
    );
    // A deep link may open this page first: make sure there is a rate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<ExchangeRateCubit>().ensureLoaded());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ProductDetailsCubit>();
    final state = context.watch<ProductDetailsCubit>().state;

    Widget centered(Widget child) => CenteredScroll(child: child);
    final body = switch (state) {
      ProductDetailsInitial() ||
      ProductDetailsLoading() => const SingleChildScrollView(
        padding: EdgeInsetsDirectional.all(KSpacing.s16),
        child: ProductDetailsSkeletonWidget(),
      ),
      ProductDetailsNotFound() => centered(
        EmptyState(
          icon: Icons.inventory_2_outlined,
          title: l10n.productNotFoundTitle,
          message: l10n.productNotFoundMessage,
          actionLabel: l10n.backToCatalog,
          onAction: () => context.goNamed(Routes.productsName),
        ),
      ),
      ProductDetailsFailure(:final error)
          when error.type == ApiErrorType.network =>
        centered(ErrorState.offline(onRetry: cubit.load)),
      ProductDetailsFailure(:final error) => centered(
        ErrorState(
          title: l10n.productLoadError,
          message: l10n.errorMessage(error),
          onRetry: cubit.load,
        ),
      ),
      final ProductDetailsSuccess s => _Details(state: s),
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.productDetailsTitle)),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _Details extends StatelessWidget {
  const new({required this.state});

  final ProductDetailsSuccess state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final p = state.product;
    final currency = context.watch<CurrencyCubit>().state;
    final rateState = context.watch<ExchangeRateCubit>().state;
    final rate = rateState.rate;
    final permissions =
        context.watch<SessionCubit>().state.user?.permissions ?? const {};
    final prices = shownPrices(p.prices, permissions);

    return ListView(
      padding: const EdgeInsetsDirectional.only(
        start: KSpacing.s16,
        end: KSpacing.s16,
        top: KSpacing.s16,
        bottom: KSpacing.bottomNavClearance,
      ),
      children: [
        ProductDetailsHeaderWidget(
          product: p,
          category: state.category,
          brand: state.brand,
        ),
        const SizedBox(height: KSpacing.s24),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.pricesSection,
                  style: typo.title.copyWith(color: colors.ink),
                ),
              ),
            ),
            CurrencyToggle(
              selected: currency,
              onChanged: (c) =>
                  unawaited(context.read<CurrencyCubit>().select(c)),
            ),
          ],
        ),
        if (currency == Currency.syp &&
            rate == null &&
            rateState is ExchangeRateUnavailable) ...[
          const SizedBox(height: KSpacing.s12),
          StatusBanner.notice(
            message: l10n.pricesInUsdNote,
            onRetry: () => unawaited(context.read<ExchangeRateCubit>().load()),
          ),
        ],
        for (final price in prices)
          if (price.tier != PriceTier.wholesale) ...[
            const SizedBox(height: KSpacing.s12),
            TierPriceCardWidget(price: price, currency: currency, rate: rate),
          ],
        // Only with viewWholesalePrice and a cost from the server; hidden
        // until the eye is pressed.
        for (final price in prices)
          if (price.tier == PriceTier.wholesale) ...[
            const SizedBox(height: KSpacing.s12),
            CostPriceCardWidget(
              price: price,
              currency: currency,
              rate: rate,
              visible: state.costVisible,
              onToggle: context.read<ProductDetailsCubit>().toggleCost,
            ),
          ],
        const SizedBox(height: KSpacing.s24),
        InfoCard(
          title: l10n.stockSection,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.stockQuantityUnit(p.stockQuantity, p.unit),
                    style: typo.bodyStrong.copyWith(
                      color: colors.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                StockBadge(level: stockLevelOf(p.stockStatus)),
              ],
            ),
          ],
        ),
        const SizedBox(height: KSpacing.s12),
        InfoCard(
          title: l10n.codesSection,
          children: [
            CodeLineWidget(
              label: l10n.barcodeLabel,
              value: p.barcode,
              missing: l10n.barcodeNone,
              copyLabel: l10n.copyBarcode,
            ),
            CodeLineWidget(
              label: l10n.skuLabel,
              value: p.sku,
              copyLabel: l10n.copySku,
            ),
          ],
        ),
      ],
    );
  }
}
