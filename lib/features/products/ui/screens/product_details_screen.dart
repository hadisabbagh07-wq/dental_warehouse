import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_shell/nav_clearance.dart';
import 'package:dental_warehouse/core/components/centered_scroll.dart';
import 'package:dental_warehouse/core/components/currency_toggle.dart';
import 'package:dental_warehouse/core/components/empty_state.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/l10n/error_messages.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/price_tier_labels.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/core/utils/routes/routes.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_state.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_codes_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_details_header_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_details_skeleton_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_stock_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/product_units_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/recognition_texts_card_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/tier_price_card_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One product: photo (or initials), name, manufacturer and category, one
/// card per price of its price group (never a cost), stock, barcode,
/// product code and description. Opens inside the Products tab, so going
/// back keeps the catalog's scroll position and filters.
class ProductDetailsScreen extends StatelessWidget {
  const new({required this.id, super.key});

  final int id;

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

class _DetailsView extends StatelessWidget {
  const new();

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

  /// Back from "صور المنتج": show the photos as they are now.
  static Future<void> _openPhotos(BuildContext context, int id) async {
    final cubit = context.read<ProductDetailsCubit>();
    await context.pushNamed<void>(
      Routes.productPhotosName,
      pathParameters: {'id': '$id'},
    );
    if (!cubit.isClosed) await cubit.refresh();
  }

  /// Back from "وحدات المنتج": read the units, prices and stock again.
  static Future<void> _openUnits(BuildContext context, int id) async {
    final cubit = context.read<ProductDetailsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.l10n.unitsSaved;
    final done = await context.pushNamed<bool>(
      Routes.productUnitsName,
      pathParameters: {'id': '$id'},
    );
    if (done ?? false) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(saved)));
    }
    if (!cubit.isClosed) await cubit.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    final p = state.product;
    final currency = context.watch<CurrencyCubit>().state;
    final canEditPhotos =
        context.watch<SessionCubit>().state.user?.can(
          Permission.editProductPhotos,
        ) ??
        false;
    final canEditUnits =
        context.watch<SessionCubit>().state.user?.can(
          Permission.editProductUnits,
        ) ??
        false;
    final canEditTexts =
        context.watch<SessionCubit>().state.user?.can(
          Permission.editRecognitionTexts,
        ) ??
        false;
    final description = p.description?.trim() ?? '';

    return ListView(
      padding: EdgeInsetsDirectional.only(
        start: KSpacing.s16,
        end: KSpacing.s16,
        top: KSpacing.s16,
        bottom: context.navClearance,
      ),
      children: [
        if (!state.connected) ...[
          StatusBanner.offline(
            onRetry: context.read<ProductDetailsCubit>().refresh,
          ),
          const SizedBox(height: KSpacing.s16),
        ],
        ProductDetailsHeaderWidget(product: p),
        if (canEditPhotos) ...[
          const SizedBox(height: KSpacing.s16),
          AppButton(
            label: p.photoUrls.isEmpty
                ? l10n.productPhotosAddAction
                : l10n.productPhotosEditAction,
            icon: Icons.photo_library_outlined,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => unawaited(_openPhotos(context, p.id)),
          ),
        ],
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
        for (final price in p.shownPrices) ...[
          const SizedBox(height: KSpacing.s12),
          TierPriceCardWidget(
            label: l10n.tierLong(p.priceLabels, price.tier),
            value: price.price?.inCurrency(currency),
          ),
        ],
        const SizedBox(height: KSpacing.s24),
        if (canEditUnits || p.units.isNotEmpty) ...[
          ProductUnitsCardWidget(
            product: p,
            currency: currency,
            canEdit: canEditUnits,
            onEdit: state.connected
                ? () => unawaited(_openUnits(context, p.id))
                : null,
          ),
          const SizedBox(height: KSpacing.s12),
        ],
        ProductStockCardWidget(product: p, connected: state.connected),
        const SizedBox(height: KSpacing.s12),
        ProductCodesCardWidget(product: p, connected: state.connected),
        if (canEditTexts) ...[
          const SizedBox(height: KSpacing.s12),
          RecognitionTextsCardWidget(product: p, connected: state.connected),
        ],
        if (description.isNotEmpty) ...[
          const SizedBox(height: KSpacing.s12),
          InfoCard(
            title: l10n.descriptionSection,
            children: [
              Text(description, style: typo.body.copyWith(color: colors.ink)),
            ],
          ),
        ],
      ],
    );
  }
}
