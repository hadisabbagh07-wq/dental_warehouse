import 'dart:async';

import 'package:dental_warehouse/core/components/add_button.dart';
import 'package:dental_warehouse/core/components/quantity_stepper.dart';
import 'package:dental_warehouse/core/components/unit_button.dart';
import 'package:dental_warehouse/core/components/unit_picker_sheet.dart';
import 'package:dental_warehouse/core/constants/design/k_spacing.dart';
import 'package:dental_warehouse/core/data/models/product_model.dart';
import 'package:dental_warehouse/core/services/currency/currency_cubit.dart';
import 'package:dental_warehouse/features/products/providers/catalog_cart/catalog_cart_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The "+" of a catalog card. Once the product is on the open invoice it is
/// a "− quantity +" stepper; "−" at 1 takes the product off.
///
/// "+" is off when the product has no price at all. Out of stock it is grey
/// and a tap says "نفدت الكمية".
/// [enabled] is false while the list comes from the device (offline).
///
/// A product with several units: "+" asks which one, and the stepper counts
/// that unit; the button beside it picks another, which gets its own line.
class CartQuantityWidget extends StatefulWidget {
  const new({
    required this.product,
    required this.enabled,
    this.onAdded,
    super.key,
  });

  final ProductModel product;
  final bool enabled;

  /// "+" put the product on the invoice.
  final VoidCallback? onAdded;

  @override
  State<CartQuantityWidget> createState() => _CartQuantityWidgetState();
}

class _CartQuantityWidgetState extends State<CartQuantityWidget> {
  /// The unit picked on this card.
  int? _picked;

  Future<void> _pick({required ProductUnitModel? from}) async {
    final cubit = context.read<CatalogCartCubit>();
    final product = widget.product;
    final unit = await showUnitPicker(
      context,
      UnitChoice.ofProduct(product, selected: from?.id),
      currency: context.read<CurrencyCubit>().state,
    );
    if (unit == null || !mounted) return;
    setState(() => _picked = unit.id);
    if (cubit.state.quantityOf(product.id, unit) > 0) return;
    unawaited(cubit.setQuantity(product, 1, unit: unit));
    widget.onAdded?.call();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final choice = product.hasUnitChoice;
    final (unit, quantity, canEdit, soldOut) = context
        .select<CatalogCartCubit, (ProductUnitModel?, int, bool, bool)>((c) {
          final picked = product.unit(_picked);
          final unit = !choice
              ? product.baseUnit
              : c.state.quantityOf(product.id, picked) > 0 && picked != null
              ? picked
              : c.state.unitOnInvoice(product);
          return (
            unit,
            choice && unit == null ? 0 : c.state.quantityOf(product.id, unit),
            c.state.canEdit,
            c.state.soldOut.contains(product.id),
          );
        });
    final editable = widget.enabled && canEdit;
    void change(int value) => unawaited(
      context.read<CatalogCartCubit>().setQuantity(product, value, unit: unit),
    );
    if (quantity == 0) {
      final out = soldOut || product.stockQuantity <= 0;
      final sellable = choice
          ? product.units.any((u) => u.startTier != null)
          : product.startTier != null;
      return AddButton(
        soldOut: out,
        onPressed: switch (editable && sellable) {
          false => null,
          true when out => context.read<CatalogCartCubit>().tellSoldOut,
          true when choice => () => unawaited(_pick(from: null)),
          true => () {
            change(1);
            widget.onAdded?.call();
          },
        },
      );
    }
    final stepper = QuantityStepper(
      value: quantity,
      min: 0,
      max: soldOut ? quantity : null,
      onChanged: editable ? change : null,
    );
    if (!choice || unit == null) return stepper;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        UnitButton(
          unit: unit.name,
          enabled: editable,
          onTap: () => unawaited(_pick(from: unit)),
        ),
        const SizedBox(width: KSpacing.s8),
        stepper,
      ],
    );
  }
}
