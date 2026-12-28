import 'dart:async';

import 'package:dental_warehouse/core/components/info_card.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/logic/business/permissions/permission.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/features/products/providers/product_details/product_details_cubit.dart';
import 'package:dental_warehouse/features/products/ui/widgets/barcode_sheet_widget.dart';
import 'package:dental_warehouse/features/products/ui/widgets/code_line_widget.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The codes on the details page: the barcode (one per unit when the product
/// has units) and the product code. An admin sets or changes a barcode with
/// the button on its line (disabled when not [connected]).
class ProductCodesCardWidget extends StatelessWidget {
  const new({required this.product, required this.connected, super.key});

  final ProductModel product;
  final bool connected;

  Future<void> _edit(BuildContext context, ProductUnitModel? unit) async {
    final details = context.read<ProductDetailsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final saved = await showBarcodeSheet(context, product, unit: unit);
    if (saved == null) return;
    if (!details.isClosed) details.show(saved.product);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved.deleted ? l10n.barcodeDeleted : l10n.barcodeSaved,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canEdit =
        context.watch<SessionCubit>().state.user?.can(
          Permission.editProductBarcode,
        ) ??
        false;

    Widget line(String label, String? barcode, {ProductUnitModel? unit}) =>
        CodeLineWidget(
          label: label,
          value: barcode,
          missing: l10n.barcodeNone,
          copyLabel: l10n.copyBarcode,
          edit: !canEdit
              ? null
              : _EditButton(
                  label: barcode == null ? l10n.barcodeAdd : l10n.barcodeEdit,
                  semanticsLabel: barcode == null
                      ? l10n.barcodeAddOf(label)
                      : l10n.barcodeEditOf(label),
                  onPressed: connected
                      ? () => unawaited(_edit(context, unit))
                      : null,
                ),
        );

    final base = product.baseUnit;
    return InfoCard(
      title: l10n.codesSection,
      children: [
        line(
          base == null ? l10n.barcodeLabel : l10n.barcodeOfUnit(base.name),
          product.barcode,
        ),
        for (final unit in product.extraUnits)
          line(l10n.barcodeOfUnit(unit.name), unit.barcode, unit: unit),
        CodeLineWidget(
          label: l10n.skuLabel,
          value: product.productCode,
          copyLabel: l10n.copySku,
        ),
      ],
    );
  }
}

class _EditButton extends StatelessWidget {
  const new({
    required this.label,
    required this.semanticsLabel,
    required this.onPressed,
  });

  final String label;

  /// Says which barcode: a product with units has several lines.
  final String semanticsLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size.square(KSpacing.minTouchTarget),
    ),
    child: Text(label, semanticsLabel: semanticsLabel),
  );
}
