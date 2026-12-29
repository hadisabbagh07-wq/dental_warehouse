import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/components/stock_badge.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/l10n/unit_text.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_context.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/stock_count_sheet_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The stock on the details page: quantity, alert level and badge, and
/// "تعديل الكمية" for an admin (disabled when not [connected]).
class ProductStockCardWidget extends StatelessWidget {
  const new({required this.product, required this.connected, super.key});

  final ProductModel product;
  final bool connected;

  Future<void> _count(BuildContext context) async {
    final details = context.read<ProductDetailsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final quantity = await showStockCountSheet(context, product);
    if (quantity != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.stockSaved(quantity))));
    }
    // Also when closed: the sheet may have seen a newer quantity.
    if (!details.isClosed) await details.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final typo = context.typo;
    const tabular = [FontFeature.tabularFigures()];
    final canCount =
        context.watch<SessionCubit>().state.user?.can(Permission.adjustStock) ??
        false;
    final base = product.baseUnit?.name;
    return InfoCard(
      title: l10n.stockSection,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.stockParts(product.stockBreakdown) ??
                        l10n.quantityIn(base, product.stockQuantity),
                    style: typo.bodyStrong.copyWith(
                      color: colors.ink,
                      fontFeatures: tabular,
                    ),
                  ),
                  if (product.stockBreakdown.length > 1)
                    Text(
                      l10n.stockTotalIn(
                        l10n.quantityIn(base, product.stockQuantity),
                      ),
                      style: typo.label.copyWith(
                        color: colors.muted,
                        fontFeatures: tabular,
                      ),
                    ),
                  if (product.minStockAlert > 0)
                    Text(
                      l10n.minStockAlertLine(product.minStockAlert),
                      style: typo.label.copyWith(
                        color: colors.muted,
                        fontFeatures: tabular,
                      ),
                    ),
                ],
              ),
            ),
            StockBadge(level: stockLevelOf(product.stockStatus)),
          ],
        ),
        if (canCount)
          AppButton(
            label: l10n.stockEdit,
            icon: Icons.inventory_outlined,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: connected ? () => unawaited(_count(context)) : null,
          ),
      ],
    );
  }
}
